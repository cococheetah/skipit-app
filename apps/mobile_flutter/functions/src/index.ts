/**
 * Import function triggers from their respective submodules:
 *
 * import {onCall} from "firebase-functions/v2/https";
 * import {onDocumentWritten} from "firebase-functions/v2/firestore";
 *
 * See a full list of supported triggers at https://firebase.google.com/docs/functions
 */

import * as functions from "firebase-functions/v2/https";
import { setGlobalOptions } from "firebase-functions/v2/options";
import * as admin from "firebase-admin";
import { getFirestore, FieldValue } from "firebase-admin/firestore";

//export * from "./callables/queues";
export * from "./triggers/queue";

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

if (!admin.apps.length) {
  admin.initializeApp();
}
setGlobalOptions({ region: "europe-west3" });
const db = getFirestore();

// ==== CUSTOMER JOIN / LEAVE ====

type JoinPayload = { queueId: string; partySize?: number };

export const joinQueue = functions.onCall<JoinPayload>(async (req) => {
  const uid = req.auth?.uid;
  if (!uid) {
    throw new functions.HttpsError("unauthenticated", "Sign in");
  }

  const { queueId, partySize: rawParty } = req.data || {};
  if (!queueId) {
    throw new functions.HttpsError("invalid-argument", "queueId required");
  }

  const partySize =
    typeof rawParty === "number" && rawParty > 0 && Number.isFinite(rawParty)
      ? Math.max(1, Math.floor(rawParty))
      : 1;

  // Use "skipit-queues" to match Firestore
  const queueRef = db.collection("skipit-queues").doc(queueId);

  // Check queue exists (outside any transaction)
  const qSnap = await queueRef.get();
  if (!qSnap.exists) {
    throw new functions.HttpsError("not-found", "Queue missing");
  }

  const memberRef = queueRef.collection("members").doc(uid);
  const mSnap = await memberRef.get();

  // Already waiting -> just return
  if (mSnap.exists && mSnap.get("status") === "waiting") {
    return { status: "already_waiting" };
  }

  // Count current waiting
  const waitingSnap = await queueRef
    .collection("members")
    .where("status", "==", "waiting")
    .get();

  const position = waitingSnap.size + 1;

  // Write membership (include userId for your listener)
  await memberRef.set(
    {
      userId: uid,
      joinedAt: FieldValue.serverTimestamp(),
      position,
      status: "waiting",
      partySize,
    },
    { merge: true }
  );

  // Update denormalized stats
  await queueRef.set(
    {
      waitingCount: FieldValue.increment(1),
      lastUpdated: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  return { status: "ok", position };
});

type LeavePayload = { queueId: string };

export const leaveQueue = functions.onCall<LeavePayload>(async (req) => {
  try {
    const uid = req.auth?.uid;
    if (!uid) {
      throw new functions.HttpsError("unauthenticated", "Sign in");
    }

    const { queueId } = req.data || {};
    if (!queueId) {
      throw new functions.HttpsError("invalid-argument", "queueId required");
    }

    const memberRef = db
      .collection("skipit-queues")
      .doc(queueId)
      .collection("members")
      .doc(uid);

    await db.runTransaction(async (tx) => {
      const snap = await tx.get(memberRef);
      if (!snap.exists) return;

      const wasWaiting = snap.get("status") === "waiting";
      const queueRef = memberRef.parent.parent; // /skipit-queues/{queueId}

      tx.delete(memberRef);

      if (queueRef) {
        tx.set(
          queueRef,
          {
            waitingCount: wasWaiting ? FieldValue.increment(-1) : FieldValue.increment(0),
            lastUpdated: FieldValue.serverTimestamp(),
          },
          { merge: true }
        );
      }
    });

    return { status: "ok" };
  } catch (err: any) {
    console.error("leaveQueue error", err);
    if (err instanceof functions.HttpsError) throw err;
    throw new functions.HttpsError(
      "internal",
      err?.message || "leaveQueue failed"
    );
  }
});

// Staff only (later: enforce custom claims)
type ServePayload = { queueId: string; count?: number };

export const serveNext = functions.onCall<ServePayload>(async (req) => {
  const { queueId, count = 1 } = req.data || {};
  if (!queueId) throw new functions.HttpsError("invalid-argument", "queueId required");

  const qRef = db.collection("skipit-queues").doc(queueId);
  const q = await qRef.get();
  if (!q.exists) throw new functions.HttpsError("not-found", "Queue missing");

  const waitingQuery = qRef
    .collection("members")
    .where("status", "==", "waiting")
    .orderBy("joinedAt", "asc")
    .limit(count);

  const batch = db.batch();
  const snap = await waitingQuery.get();
  snap.forEach((doc) =>
    batch.set(
      doc.ref,
      { status: "served", servedAt: FieldValue.serverTimestamp() },
      { merge: true }
    )
  );
  await batch.commit();

  if (snap.size > 0) {
    await qRef.set(
      {
        waitingCount: FieldValue.increment(-snap.size),
        lastUpdated: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  }

  return { served: snap.size };
});

// dequeue a specific party
export const serveMember = functions.onCall(async (req) => {
  const { queueId, memberId } = req.data || {};
  if (!queueId || !memberId) {
    throw new functions.HttpsError("invalid-argument", "queueId and memberId required");
  }

  const memberRef = db.doc(`skipit-queues/${queueId}/members/${memberId}`);
  const qRef = db.doc(`skipit-queues/${queueId}`);

  const result = await db.runTransaction(async (tx) => {
    const snap = await tx.get(memberRef);
    if (!snap.exists) return { served: false };

    const wasWaiting = snap.get("status") === "waiting";
    tx.set(
      memberRef,
      {
        status: "served",
        servedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );

    if (wasWaiting) {
      tx.set(
        qRef,
        {
          waitingCount: FieldValue.increment(-1),
          lastUpdated: FieldValue.serverTimestamp(),
        },
        { merge: true }
      );
    }

    return { served: true };
  });

  return result;
});

// ===================== BUSINESS-SIDE QUEUE OPS =====================

type QueueSettings = {
  name: string;
  averageServiceSeconds?: number;
  maxPartySize?: number;
  status?: "open" | "closed" | "preparing";
};

function assertAuth(req: functions.CallableRequest<any>) {
  if (!req.auth) {
    throw new functions.HttpsError("unauthenticated", "Sign in required.");
  }
}

async function assertBusiness(req: functions.CallableRequest<any>) {
  assertAuth(req);
  const token: any = req.auth!.token;
  const hasClaim =
    token?.roles && Array.isArray(token.roles) && token.roles.includes("business");
  if (hasClaim) return;

  // Fallback: check user document role in Firestore to avoid blocking if claims were not set
  const uid = req.auth!.uid;
  const userSnap = await db.collection("users").doc(uid).get();
  const role = userSnap.get("role");
  if (role === "business") return;

  throw new functions.HttpsError("permission-denied", "Business role required.");
}

// create a new queue document at /skipit-queues/{queueId} // go to our Firestore to see format and stuff
export const createQueue = functions.onCall(async (req) => {
  await assertBusiness(req);
  const {
    name,
    averageServiceSeconds = 300,
    maxPartySize = 6,
  } = (req.data?.settings ?? {}) as QueueSettings;

  if (!name || typeof name !== "string") {
    throw new functions.HttpsError("invalid-argument", "settings.name is required");
  }

  const token: any = req.auth!.token;
  const queueRef = db.collection("skipit-queues").doc();
  const now = FieldValue.serverTimestamp();

  const payload = {
    name,
    status: "open" as const,
    averageServiceSeconds,
    avgServiceRatePerMin:
      averageServiceSeconds > 0 ? 60 / averageServiceSeconds : null,
    maxPartySize,
    waitingCount: 0,
    createdAt: now,
    updatedAt: now,
    createdBy: req.auth!.uid,
    businessId: token.businessId ?? null,
  };

  await queueRef.set(payload);
  return { queueId: queueRef.id, ...payload };
});

// update limited queue settings
export const updateQueueSettings = functions.onCall(async (req) => {
  await assertBusiness(req);
  const { queueId, patch } = req.data as {
    queueId: string;
    patch: Partial<QueueSettings>;
  };
  if (!queueId || typeof patch !== "object") {
    throw new functions.HttpsError("invalid-argument", "queueId and patch required");
  }

  const allowed: (keyof QueueSettings)[] = [
    "name",
    "averageServiceSeconds",
    "maxPartySize",
    "status",
  ];
  const update: Record<string, unknown> = {
    updatedAt: FieldValue.serverTimestamp(),
  };
  for (const k of allowed) {
    if (k in (patch ?? {})) update[k] = (patch as any)[k];
  }

  if ("averageServiceSeconds" in (patch ?? {})) {
    const val = (patch as any)["averageServiceSeconds"];
    if (typeof val === "number" && val > 0) {
      update["avgServiceRatePerMin"] = 60 / val;
    }
  }

  await db.doc(`skipit-queues/${queueId}`).update(update);
  return { ok: true };
});

export const openQueue = functions.onCall(async (req) => {
  await assertBusiness(req);
  const { queueId } = req.data || {};
  if (!queueId) throw new functions.HttpsError("invalid-argument", "queueId required");
  await db.doc(`skipit-queues/${queueId}`).update({
    status: "open",
    updatedAt: FieldValue.serverTimestamp(),
  });
  return { ok: true };
});

export const closeQueue = functions.onCall(async (req) => {
  await assertBusiness(req);
  const { queueId } = req.data || {};
  if (!queueId) throw new functions.HttpsError("invalid-argument", "queueId required");
  await db.doc(`skipit-queues/${queueId}`).update({
    status: "closed",
    updatedAt: FieldValue.serverTimestamp(),
  });
  return { ok: true };
});

export const callNext = functions.onCall(async (req) => {
  await assertBusiness(req);
  const { queueId } = req.data || {};
  if (!queueId) throw new functions.HttpsError("invalid-argument", "queueId required");

  const qRef = db.doc(`skipit-queues/${queueId}`);
  const waitingQuery = qRef
    .collection("members")
    .where("status", "==", "waiting")
    .orderBy("joinedAt", "asc")
    .limit(1);

  const snap = await waitingQuery.get();
  if (snap.empty) return { member: null };

  const memberRef = snap.docs[0].ref;

  await db.runTransaction(async (tx) => {
    const cur = await tx.get(memberRef);
    if (!cur.exists || cur.get("status") !== "waiting") return;
    tx.update(memberRef, {
      status: "called",
      calledAt: FieldValue.serverTimestamp(),
    });
    tx.set(
      qRef,
      {
        waitingCount: FieldValue.increment(-1),
        lastUpdated: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  });

  const updated = await memberRef.get();
  return { member: { id: updated.id, ...updated.data() } };
});

export const peekQueue = functions.onCall(async (req) => {
  await assertBusiness(req);
  const { queueId } = req.data || {};
  if (!queueId) throw new functions.HttpsError("invalid-argument", "queueId required");

  const qRef = db.doc(`skipit-queues/${queueId}`);
  const [qSnap, waitingSnap, calledSnap] = await Promise.all([
    qRef.get(),
    qRef.collection("members").where("status", "==", "waiting").get(),
    qRef.collection("members").where("status", "==", "called").get(),
  ]);

  if (!qSnap.exists) {
    throw new functions.HttpsError("not-found", "Queue not found");
  }

  const avgSrv = qSnap.get("averageServiceSeconds") ?? 300;
  const waiting = waitingSnap.size;
  const etaMinutes = Math.ceil((waiting * avgSrv) / 60);

  return {
    queue: { id: qSnap.id, ...qSnap.data() },
    counts: { waiting, called: calledSnap.size },
    etaMinutes,
  };
});