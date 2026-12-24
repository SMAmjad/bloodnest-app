/**
 * BloodNest Cloud Functions
 *
 * - onRequestCreated  : alert compatible, eligible donors and hospitals with
 *                       stock within 15 km of a new blood request.
 * - onRequestUpdated  : tell the patient when someone offers help; credit the
 *                       donor when the patient marks the request completed.
 * - eligibilityReminder (daily): tell donors when they can donate again.
 */
import { initializeApp } from "firebase-admin/app";
import {
  FieldValue,
  getFirestore,
  GeoPoint,
  Timestamp,
} from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import { logger, setGlobalOptions } from "firebase-functions/v2";
import {
  onDocumentCreated,
  onDocumentUpdated,
} from "firebase-functions/v2/firestore";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { distanceBetween, geohashQueryBounds } from "geofire-common";

initializeApp();
const db = getFirestore();

// Keep functions in the same region as the Firestore database.
const REGION = "asia-south1";
setGlobalOptions({ region: REGION, maxInstances: 10 });

const MATCH_RADIUS_KM = 15;
const DONATION_INTERVAL_DAYS = 90;
const CHANNEL_ID = "emergency_requests";
const DAY_MS = 24 * 60 * 60 * 1000;

/** Red-cell compatibility: recipient -> donor groups it can receive. */
const CAN_RECEIVE_FROM: Record<string, string[]> = {
  "O-": ["O-"],
  "O+": ["O+", "O-"],
  "A-": ["A-", "O-"],
  "A+": ["A+", "A-", "O+", "O-"],
  "B-": ["B-", "O-"],
  "B+": ["B+", "B-", "O+", "O-"],
  "AB-": ["AB-", "A-", "B-", "O-"],
  "AB+": ["A+", "A-", "B+", "B-", "AB+", "AB-", "O+", "O-"],
};

interface Alert {
  title: string;
  body: string;
  type: string;
  requestId?: string;
}

/** Profiles of a role within the radius of a point. */
async function profilesNear(
  center: GeoPoint,
  role: "donor" | "hospital",
): Promise<Array<{ id: string; data: FirebaseFirestore.DocumentData; km: number }>> {
  const c: [number, number] = [center.latitude, center.longitude];
  const bounds = geohashQueryBounds(c, MATCH_RADIUS_KM * 1000);
  const snaps = await Promise.all(
    bounds.map(([start, end]) =>
      db
        .collection("profiles")
        .where("role", "==", role)
        .orderBy("geo.geohash")
        .startAt(start)
        .endAt(end)
        .get(),
    ),
  );

  const seen = new Set<string>();
  const out: Array<{ id: string; data: FirebaseFirestore.DocumentData; km: number }> = [];
  for (const snap of snaps) {
    for (const doc of snap.docs) {
      if (seen.has(doc.id)) continue;
      seen.add(doc.id);
      const p = doc.get("geo.geopoint") as GeoPoint | undefined;
      if (!p) continue;
      const km = distanceBetween([p.latitude, p.longitude], c);
      if (km <= MATCH_RADIUS_KM) out.push({ id: doc.id, data: doc.data(), km });
    }
  }
  return out;
}

/**
 * Stores an in-app notification for each user and sends a push to every
 * device they're signed in on (if they allow notifications). Invalid tokens
 * are cleaned up.
 */
async function notifyUsers(uids: string[], alert: Alert): Promise<void> {
  if (uids.length === 0) return;
  const unique = [...new Set(uids)];

  const userDocs = await db.getAll(...unique.map((u) => db.doc(`users/${u}`)));

  const batch = db.batch();
  const sends: Array<Promise<void>> = [];

  for (const userDoc of userDocs) {
    if (!userDoc.exists) continue;
    batch.set(userDoc.ref.collection("notifications").doc(), {
      ...alert,
      requestId: alert.requestId ?? null,
      read: false,
      createdAt: FieldValue.serverTimestamp(),
    });

    const enabled = userDoc.get("notificationsEnabled") !== false;
    const tokens = (userDoc.get("fcmTokens") as string[] | undefined) ?? [];
    if (!enabled || tokens.length === 0) continue;

    sends.push(
      getMessaging()
        .sendEachForMulticast({
          tokens,
          notification: { title: alert.title, body: alert.body },
          data: { type: alert.type, requestId: alert.requestId ?? "" },
          android: {
            priority: "high",
            notification: { channelId: CHANNEL_ID, sound: "default" },
          },
          apns: { payload: { aps: { sound: "default" } } },
        })
        .then(async (res) => {
          const dead = res.responses
            .map((r, i) =>
              !r.success &&
              (r.error?.code === "messaging/registration-token-not-registered" ||
                r.error?.code === "messaging/invalid-registration-token")
                ? tokens[i]
                : null,
            )
            .filter((t): t is string => t !== null);
          if (dead.length > 0) {
            await userDoc.ref.update({
              fcmTokens: FieldValue.arrayRemove(...dead),
            });
          }
        })
        .catch((e) => logger.warn("Push failed", { uid: userDoc.id, e })),
    );
  }

  await Promise.all([batch.commit(), ...sends]);
}

// ----------------------------------------------------------------------------

export const onRequestCreated = onDocumentCreated(
  "blood_requests/{requestId}",
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const r = snap.data();
    const requestId = event.params.requestId;
    const center = r.geo?.geopoint as GeoPoint | undefined;
    if (!center) return;

    const group = r.bloodGroup as string;
    const compatible = CAN_RECEIVE_FROM[group] ?? [];
    const eligibleBefore = Date.now() - DONATION_INTERVAL_DAYS * DAY_MS;

    const [donors, hospitals] = await Promise.all([
      profilesNear(center, "donor"),
      profilesNear(center, "hospital"),
    ]);

    const donorIds = donors
      .filter(({ id, data }) => {
        if (id === r.patientId) return false;
        if (!compatible.includes(data.bloodGroup)) return false;
        if (data.isAvailable === false) return false;
        const last = data.lastDonationAt as Timestamp | undefined;
        return !last || last.toMillis() <= eligibleBefore;
      })
      .map((d) => d.id);

    const hospitalIds = hospitals
      .filter(({ id, data }) => {
        if (id === r.patientId) return false;
        const inv = (data.inventory ?? {}) as Record<string, number>;
        return compatible.some((g) => (inv[g] ?? 0) > 0);
      })
      .map((h) => h.id);

    const urgent = r.urgency === "high" ? "URGENT: " : "";
    const where = r.address ? ` near ${r.address}` : " near you";

    await Promise.all([
      notifyUsers(donorIds, {
        title: `${urgent}${group} blood needed`,
        body: `${r.units} unit(s) needed${where}. Can you help?`,
        type: "new_request",
        requestId,
      }),
      notifyUsers(hospitalIds, {
        title: `${urgent}Patient needs ${group} blood`,
        body: `${r.units} unit(s) requested${where}. Your hospital has compatible stock.`,
        type: "new_request",
        requestId,
      }),
      notifyUsers([r.patientId], {
        title: "Request successfully posted",
        body:
          donorIds.length + hospitalIds.length > 0
            ? `We alerted ${donorIds.length} donor(s) and ${hospitalIds.length} hospital(s) within ${MATCH_RADIUS_KM} km.`
            : `We'll keep looking for donors within ${MATCH_RADIUS_KM} km.`,
        type: "request_posted",
        requestId,
      }),
    ]);

    logger.info("Request alerts sent", {
      requestId,
      donors: donorIds.length,
      hospitals: hospitalIds.length,
    });
  },
);

export const onRequestUpdated = onDocumentUpdated(
  "blood_requests/{requestId}",
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!before || !after) return;
    const requestId = event.params.requestId;

    // Someone offered to help -> tell the patient.
    const prev = new Set<string>(before.responderIds ?? []);
    const added = ((after.responderIds ?? []) as string[]).filter((u) => !prev.has(u));
    for (const uid of added) {
      const p = await db.doc(`profiles/${uid}`).get();
      const name =
        p.get("role") === "hospital"
          ? (p.get("hospitalName") ?? p.get("name"))
          : p.get("name");
      await notifyUsers([after.patientId], {
        title: `${name ?? "A donor"} can help!`,
        body: `They offered to help with your ${after.bloodGroup} request. Tap to contact them.`,
        type: "responder",
        requestId,
      });
    }

    // Completed with a confirmed donor -> record the donation for them.
    const completedNow =
      before.status !== "completed" && after.status === "completed";
    const donorId = after.fulfilledBy as string | undefined;
    if (completedNow && donorId) {
      const profileRef = db.doc(`profiles/${donorId}`);
      const profile = await profileRef.get();
      if (profile.get("role") === "donor") {
        const now = Timestamp.now();
        await db
          .batch()
          .set(db.collection("donations").doc(), {
            donorId,
            requestId,
            date: now,
            units: 1,
            place: after.address ?? "",
            source: "request",
            createdAt: FieldValue.serverTimestamp(),
          })
          .update(profileRef, {
            lastDonationAt: now,
            donationCount: FieldValue.increment(1),
            updatedAt: FieldValue.serverTimestamp(),
          })
          .commit();
      }
      await notifyUsers([donorId], {
        title: "Thank you for donating! ❤️",
        body: `${after.patientName ?? "The patient"} confirmed your help. You just saved a life.`,
        type: "thanks",
        requestId,
      });
    }
  },
);

export const eligibilityReminder = onSchedule(
  { schedule: "0 10 * * *", timeZone: "Asia/Karachi" },
  async () => {
    // Donors whose 90-day wait ended in the last 24 hours.
    const end = Date.now() - DONATION_INTERVAL_DAYS * DAY_MS;
    const start = end - DAY_MS;
    const snap = await db
      .collection("profiles")
      .where("role", "==", "donor")
      .where("lastDonationAt", ">", Timestamp.fromMillis(start))
      .where("lastDonationAt", "<=", Timestamp.fromMillis(end))
      .get();

    await notifyUsers(
      snap.docs.map((d) => d.id),
      {
        title: "You're eligible to donate again!",
        body: "It's been 90 days since your last donation. Someone nearby may need you.",
        type: "eligible",
      },
    );
    logger.info("Eligibility reminders sent", { count: snap.size });
  },
);
