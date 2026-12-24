// Security rules tests. Run with the Firestore emulator:
//   npm run test:emulator
import { readFileSync } from "node:fs";
import { after, before, beforeEach, describe, test } from "node:test";

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from "@firebase/rules-unit-testing";
import {
  arrayUnion,
  doc,
  getDoc,
  setDoc,
  Timestamp,
  updateDoc,
} from "firebase/firestore";

let env;

const PATIENT = "patient1";
const DONOR = "donor1";
const DONOR2 = "donor2";
const OTHER_PATIENT = "patient2";

const geo = { geohash: "tsq4", geopoint: null };

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-bloodnest",
    firestore: { rules: readFileSync(new URL("../../firestore.rules", import.meta.url), "utf8") },
  });
});

after(async () => env?.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  // Seed with rules disabled.
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, "profiles", PATIENT), { name: "Hassan", role: "patient", phone: "0300" });
    await setDoc(doc(db, "profiles", OTHER_PATIENT), { name: "Sara", role: "patient", phone: "0301" });
    await setDoc(doc(db, "profiles", DONOR), { name: "Ayesha", role: "donor", phone: "0321", bloodGroup: "A+" });
    await setDoc(doc(db, "profiles", DONOR2), { name: "Bilal", role: "donor", phone: "0333", bloodGroup: "O-" });
    await setDoc(doc(db, "users", DONOR), { email: "d@x.com", fcmTokens: ["t1"] });
    await setDoc(doc(db, "users", DONOR, "notifications", "n1"), { title: "Hi", body: "", read: false });
    await setDoc(doc(db, "blood_requests", "r1"), {
      patientId: PATIENT, patientName: "Hassan", patientPhone: "0300", bloodGroup: "A+",
      units: 2, urgency: "high", status: "pending", address: "Clifton", message: "",
      geo, responderIds: [],
    });
    await setDoc(doc(db, "donations", "x1"), { donorId: DONOR, date: Timestamp.now() });
  });
});

const as = (uid) => env.authenticatedContext(uid).firestore();
const anon = () => env.unauthenticatedContext().firestore();

const newRequest = (overrides = {}) => ({
  patientId: PATIENT, patientName: "Hassan", patientPhone: "0300", bloodGroup: "B+",
  units: 1, urgency: "medium", status: "pending", address: "", message: "",
  geo, responderIds: [], ...overrides,
});

describe("users (private)", () => {
  test("owner can read own user doc", () => assertSucceeds(getDoc(doc(as(DONOR), "users", DONOR))));
  test("others cannot read it", () => assertFails(getDoc(doc(as(PATIENT), "users", DONOR))));
  test("owner can save push token", () =>
    assertSucceeds(updateDoc(doc(as(DONOR), "users", DONOR), { fcmTokens: arrayUnion("t2") })));
  test("unknown fields are rejected", () =>
    assertFails(updateDoc(doc(as(DONOR), "users", DONOR), { isAdmin: true })));
  test("owner can mark a notification read", () =>
    assertSucceeds(updateDoc(doc(as(DONOR), "users", DONOR, "notifications", "n1"), { read: true })));
  test("owner cannot rewrite notification text", () =>
    assertFails(updateDoc(doc(as(DONOR), "users", DONOR, "notifications", "n1"), { title: "x" })));
  test("others cannot read notifications", () =>
    assertFails(getDoc(doc(as(PATIENT), "users", DONOR, "notifications", "n1"))));
});

describe("profiles (public)", () => {
  test("signed-in users can read profiles", () => assertSucceeds(getDoc(doc(as(PATIENT), "profiles", DONOR))));
  test("signed-out users cannot", () => assertFails(getDoc(doc(anon(), "profiles", DONOR))));
  test("user can create own profile", () =>
    assertSucceeds(setDoc(doc(as("new1"), "profiles", "new1"), { name: "New", role: "donor", phone: "1", donationCount: 0 })));
  test("cannot create someone else's profile", () =>
    assertFails(setDoc(doc(as("new1"), "profiles", "new2"), { name: "New", role: "donor", phone: "1" })));
  test("invalid role is rejected", () =>
    assertFails(setDoc(doc(as("new1"), "profiles", "new1"), { name: "New", role: "admin", phone: "1" })));
  test("cannot start with fake donations", () =>
    assertFails(setDoc(doc(as("new1"), "profiles", "new1"), { name: "New", role: "donor", phone: "1", donationCount: 50 })));
  test("role cannot be changed", () =>
    assertFails(updateDoc(doc(as(PATIENT), "profiles", PATIENT), { role: "hospital" })));
  test("owner can edit own details", () =>
    assertSucceeds(updateDoc(doc(as(DONOR), "profiles", DONOR), { phone: "0322", isAvailable: false })));
  test("cannot edit others' profiles", () =>
    assertFails(updateDoc(doc(as(PATIENT), "profiles", DONOR), { isAvailable: false })));
});

describe("blood requests", () => {
  test("patient can post a valid request", () =>
    assertSucceeds(setDoc(doc(as(PATIENT), "blood_requests", "new"), newRequest())));
  test("cannot post on behalf of someone else", () =>
    assertFails(setDoc(doc(as(OTHER_PATIENT), "blood_requests", "new"), newRequest())));
  test("more than 10 units is rejected", () =>
    assertFails(setDoc(doc(as(PATIENT), "blood_requests", "new"), newRequest({ units: 11 }))));
  test("must start as pending", () =>
    assertFails(setDoc(doc(as(PATIENT), "blood_requests", "new"), newRequest({ status: "completed" }))));
  test("cannot start with fake responders", () =>
    assertFails(setDoc(doc(as(PATIENT), "blood_requests", "new"), newRequest({ responderIds: [DONOR] }))));

  test("patient can cancel own request", () =>
    assertSucceeds(updateDoc(doc(as(PATIENT), "blood_requests", "r1"), { status: "cancelled" })));
  test("others cannot cancel it", () =>
    assertFails(updateDoc(doc(as(OTHER_PATIENT), "blood_requests", "r1"), { status: "cancelled" })));
  test("patient cannot change blood group after posting", () =>
    assertFails(updateDoc(doc(as(PATIENT), "blood_requests", "r1"), { bloodGroup: "O-" })));

  test("donor can offer help", () =>
    assertSucceeds(updateDoc(doc(as(DONOR), "blood_requests", "r1"), {
      responderIds: arrayUnion(DONOR), status: "matched",
    })));
  test("a patient cannot offer help", () =>
    assertFails(updateDoc(doc(as(OTHER_PATIENT), "blood_requests", "r1"), {
      responderIds: arrayUnion(OTHER_PATIENT), status: "matched",
    })));
  test("donor cannot add someone else", () =>
    assertFails(updateDoc(doc(as(DONOR), "blood_requests", "r1"), {
      responderIds: arrayUnion(DONOR2), status: "matched",
    })));
  test("donor cannot mark request completed", () =>
    assertFails(updateDoc(doc(as(DONOR), "blood_requests", "r1"), { status: "completed" })));

  test("patient can complete crediting a real responder", async () => {
    await updateDoc(doc(as(DONOR), "blood_requests", "r1"), { responderIds: arrayUnion(DONOR), status: "matched" });
    await assertSucceeds(updateDoc(doc(as(PATIENT), "blood_requests", "r1"), { status: "completed", fulfilledBy: DONOR }));
  });
  test("cannot credit someone who never responded", () =>
    assertFails(updateDoc(doc(as(PATIENT), "blood_requests", "r1"), { status: "completed", fulfilledBy: DONOR2 })));
  test("a completed request cannot be reopened", async () => {
    await updateDoc(doc(as(PATIENT), "blood_requests", "r1"), { status: "completed" });
    await assertFails(updateDoc(doc(as(PATIENT), "blood_requests", "r1"), { status: "pending" }));
  });
});

describe("donations", () => {
  test("donor can read own donations", () => assertSucceeds(getDoc(doc(as(DONOR), "donations", "x1"))));
  test("others cannot", () => assertFails(getDoc(doc(as(PATIENT), "donations", "x1"))));
  test("donor can record own donation", () =>
    assertSucceeds(setDoc(doc(as(DONOR), "donations", "new"), { donorId: DONOR, date: Timestamp.now() })));
  test("cannot record for someone else", () =>
    assertFails(setDoc(doc(as(PATIENT), "donations", "new"), { donorId: DONOR, date: Timestamp.now() })));
  test("future dates are rejected", () =>
    assertFails(setDoc(doc(as(DONOR), "donations", "new"), {
      donorId: DONOR, date: Timestamp.fromMillis(Date.now() + 7 * 864e5),
    })));
});
