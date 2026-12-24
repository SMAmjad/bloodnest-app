// End-to-end tests for the Cloud Functions, run against the emulators:
//   npm run test:emulator
import assert from "node:assert/strict";
import { after, before, describe, test } from "node:test";

import { deleteApp, initializeApp } from "firebase-admin/app";
import { FieldValue, getFirestore, GeoPoint, Timestamp } from "firebase-admin/firestore";
import { geohashForLocation } from "geofire-common";

const app = initializeApp({ projectId: "demo-bloodnest" }, "functions-test");
const db = getFirestore(app);

const CLIFTON = [24.8138, 67.03];
const NEAR = [24.83, 67.04]; // ~2 km
const FAR = [25.0, 67.2]; // ~27 km

const geo = ([lat, lng]) => ({ geopoint: new GeoPoint(lat, lng), geohash: geohashForLocation([lat, lng]) });
const daysAgo = (d) => Timestamp.fromMillis(Date.now() - d * 864e5);

async function person(uid, profile) {
  await db.doc(`profiles/${uid}`).set(profile);
  await db.doc(`users/${uid}`).set({ email: `${uid}@test.com`, fcmTokens: [], notificationsEnabled: true });
}

async function notifications(uid) {
  const snap = await db.collection(`users/${uid}/notifications`).get();
  return snap.docs.map((d) => d.data());
}

async function waitFor(check, what, timeoutMs = 30000) {
  const start = Date.now();
  while (Date.now() - start < timeoutMs) {
    const result = await check();
    if (result) return result;
    await new Promise((r) => setTimeout(r, 500));
  }
  throw new Error(`Timed out waiting for: ${what}`);
}

const P = "fn_patient";
const D_NEAR = "fn_donor_near_Apos";
const D_ONEG = "fn_donor_near_Oneg";
const D_BPOS = "fn_donor_near_Bpos";
const D_FAR = "fn_donor_far_Apos";
const D_RECENT = "fn_donor_recent";
const D_OFF = "fn_donor_unavailable";
const H_STOCK = "fn_hospital_stock";
const H_EMPTY = "fn_hospital_empty";
let requestId;

before(async () => {
  await person(P, { name: "Hassan", role: "patient", phone: "0300", bloodGroup: "A+" });
  await person(D_NEAR, { name: "Ayesha", role: "donor", phone: "1", bloodGroup: "A+", isAvailable: true, geo: geo(NEAR) });
  await person(D_ONEG, { name: "Bilal", role: "donor", phone: "2", bloodGroup: "O-", isAvailable: true, geo: geo(NEAR) });
  await person(D_BPOS, { name: "Sana", role: "donor", phone: "3", bloodGroup: "B+", isAvailable: true, geo: geo(NEAR) });
  await person(D_FAR, { name: "Far", role: "donor", phone: "4", bloodGroup: "A+", isAvailable: true, geo: geo(FAR) });
  await person(D_RECENT, { name: "Recent", role: "donor", phone: "5", bloodGroup: "A+", isAvailable: true, lastDonationAt: daysAgo(10), geo: geo(NEAR) });
  await person(D_OFF, { name: "Off", role: "donor", phone: "6", bloodGroup: "A+", isAvailable: false, geo: geo(NEAR) });
  await person(H_STOCK, { name: "Admin", hospitalName: "City Hospital", role: "hospital", phone: "7", inventory: { "A-": 3 }, geo: geo(NEAR) });
  await person(H_EMPTY, { name: "Admin", hospitalName: "Empty Hospital", role: "hospital", phone: "8", inventory: { "B+": 9 }, geo: geo(NEAR) });
});

after(async () => deleteApp(app));

describe("onRequestCreated", () => {
  test("alerts only compatible, eligible, available people within 15 km", async () => {
    const ref = await db.collection("blood_requests").add({
      patientId: P, patientName: "Hassan", patientPhone: "0300", bloodGroup: "A+", units: 2,
      urgency: "high", status: "pending", address: "Clifton, Karachi", message: "",
      geo: geo(CLIFTON), responderIds: [], createdAt: FieldValue.serverTimestamp(),
    });
    requestId = ref.id;

    const posted = await waitFor(async () => {
      const list = await notifications(P);
      return list.find((n) => n.type === "request_posted" && n.requestId === requestId);
    }, "patient 'request posted' notification");
    assert.match(posted.body, /2 donor\(s\) and 1 hospital\(s\)/);

    for (const uid of [D_NEAR, D_ONEG, H_STOCK]) {
      const list = await notifications(uid);
      assert.ok(list.some((n) => n.requestId === requestId), `${uid} should be alerted`);
    }
    for (const uid of [D_BPOS, D_FAR, D_RECENT, D_OFF, H_EMPTY]) {
      const list = await notifications(uid);
      assert.equal(list.filter((n) => n.requestId === requestId).length, 0, `${uid} must NOT be alerted`);
    }
    const urgent = (await notifications(D_NEAR)).find((n) => n.requestId === requestId);
    assert.match(urgent.title, /^URGENT: A\+ blood needed/);
  });
});

describe("onRequestUpdated", () => {
  test("patient is told when a donor offers help", async () => {
    await db.doc(`blood_requests/${requestId}`).update({
      responderIds: FieldValue.arrayUnion(D_NEAR), status: "matched",
    });
    const n = await waitFor(async () => (await notifications(P)).find((x) => x.type === "responder"), "responder notification");
    assert.equal(n.title, "Ayesha can help!");
    assert.equal(n.requestId, requestId);
  });

  test("completing with a donor credits their donation", async () => {
    await db.doc(`blood_requests/${requestId}`).update({ status: "completed", fulfilledBy: D_NEAR });

    const donation = await waitFor(async () => {
      const s = await db.collection("donations").where("donorId", "==", D_NEAR).get();
      return s.docs[0]?.data();
    }, "donation record");
    assert.equal(donation.requestId, requestId);

    const profile = (await db.doc(`profiles/${D_NEAR}`).get()).data();
    assert.equal(profile.donationCount, 1);
    assert.ok(profile.lastDonationAt);

    await waitFor(async () => (await notifications(D_NEAR)).find((x) => x.type === "thanks"), "thank-you notification");
  });
});
