/**
 * Import function triggers from their respective submodules:
 *
 * import {onCall} from "firebase-functions/v2/https";
 * import {onDocumentWritten} from "firebase-functions/v2/firestore";
 *
 * See a full list of supported triggers at https://firebase.google.com/docs/functions
 */

import * as functions from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import { getFirestore, FieldValue } from "firebase-admin/firestore";

// Start writing functions
// https://firebase.google.com/docs/functions/typescript

// For cost control, you can set the maximum number of containers that can be
// running at the same time. This helps mitigate the impact of unexpected
// traffic spikes by instead downgrading performance. This limit is a
// per-function limit. You can override the limit for each function using the
// `maxInstances` option in the function's options, e.g.
// `onRequest({ maxInstances: 5 }, (req, res) => { ... })`.
// NOTE: setGlobalOptions does not apply to functions using the v1 API. V1
// functions should each use functions.runWith({ maxInstances: 10 }) instead.
// In the v1 API, each function can only serve one request per container, so
// this will be the maximum concurrent request count.

admin.initializeApp();
const db = getFirestore();

type JoinPayload = { queueId: string };

export const joinQueue = functions.onCall<JoinPayload>(async (req) => {
  const uid = req.auth?.uid;
  if (!uid) throw new functions.HttpsError("unauthenticated", "Sign in");
  const { queueId } = req.data || {};
  if (!queueId) throw new functions.HttpsError("invalid-argument", "queueId required");

  const queueRef = db.collection("queues").doc(queueId);
  const memberRef = queueRef.collection("members").doc(uid);

  return await db.runTransaction(async (tx) => {
    const [qSnap, mSnap] = await Promise.all([tx.get(queueRef), tx.get(memberRef)]);
    if (!qSnap.exists) throw new functions.HttpsError("not-found", "Queue missing");

    if (mSnap.exists && mSnap.get("status") === "waiting") {
      return { status: "already_waiting" };
    }

    // Count current waiting members
    const waitingSnap = await tx.get(
      queueRef.collection("members").where("status", "==", "waiting")
    );
    const position = waitingSnap.size + 1;

    tx.set(memberRef, {
      joinedAt: FieldValue.serverTimestamp(),
      position,
      status: "waiting",
    }, { merge: true });

    // Optional: bump waitingCount (denormalized)
    tx.set(queueRef, { waitingCount: FieldValue.increment(1), lastUpdated: FieldValue.serverTimestamp() }, { merge: true });

    return { status: "ok", position };
  });
});

type LeavePayload = { queueId: string };
export const leaveQueue = functions.onCall<LeavePayload>(async (req) => {
  const uid = req.auth?.uid;
  if (!uid) throw new functions.HttpsError("unauthenticated", "Sign in");
  const { queueId } = req.data || {};
  if (!queueId) throw new functions.HttpsError("invalid-argument", "queueId required");

  const memberRef = db.collection("queues").doc(queueId).collection("members").doc(uid);
  const snap = await memberRef.get();
  const wasWaiting = snap.exists && snap.get("status") === "waiting";

  await memberRef.set({ status: "left" }, { merge: true });

  if (wasWaiting) {
    await memberRef.parent.parent!.set(
      { waitingCount: FieldValue.increment(-1), lastUpdated: FieldValue.serverTimestamp() },
      { merge: true }
    );
  }
  return { status: "ok" };
});

// Staff only (later: enforce custom claims)
type ServePayload = { queueId: string; count?: number };
export const serveNext = functions.onCall<ServePayload>(async (req) => {
  const { queueId, count = 1 } = req.data || {};
  if (!queueId) throw new functions.HttpsError("invalid-argument", "queueId required");

  const qRef = db.collection("queues").doc(queueId);
  const q = await qRef.get();
  if (!q.exists) throw new functions.HttpsError("not-found", "Queue missing");

  const waitingQuery = qRef.collection("members")
    .where("status", "==", "waiting")
    .orderBy("joinedAt", "asc")
    .limit(count);

  const batch = db.batch();
  const snap = await waitingQuery.get();
  snap.forEach(doc => batch.set(doc.ref, { status: "served" }, { merge: true }));
  await batch.commit();

  if (snap.size > 0) {
    await qRef.set({ waitingCount: FieldValue.increment(-snap.size), lastUpdated: FieldValue.serverTimestamp() }, { merge: true });
  }

  return { served: snap.size };
});

// export const helloWorld = onRequest((request, response) => {
//   logger.info("Hello logs!", {structuredData: true});
//   response.send("Hello from Firebase!");
// });
