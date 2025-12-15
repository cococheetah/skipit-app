import { onDocumentWritten } from "firebase-functions/v2/firestore";
import * as admin from "firebase-admin";
import { getFirestore, FieldValue } from "firebase-admin/firestore";
import type { firestore } from "firebase-admin";
import { Message } from "firebase-admin/messaging";

if (!admin.apps.length) {
  admin.initializeApp();
}
const db = getFirestore();

type MemberDoc = {
  status?: "waiting" | "called" | "served" | "left";
  joinedAt?: firestore.Timestamp;
  position?: number;
  calledAt?: firestore.Timestamp;
  partySize?: number;
  servedAt?: firestore.Timestamp;
};

const NOTIFY_TOP_N = 3;
const DEFAULT_AVG_WAIT_SECONDS = 300;

async function recomputePositionsAndStats(
  queueId: string,
  changedMemberId?: string,
  before?: MemberDoc
) {
  const qRef = db.collection("skipit-queues").doc(queueId);
  const membersCol = qRef.collection("members");

  const queueSnap = await qRef.get();
  const avgSrvSeconds = (() => {
    const raw = queueSnap.get("averageServiceSeconds");
    return typeof raw === "number" && raw > 0 ? raw : DEFAULT_AVG_WAIT_SECONDS;
  })();

  // Get all waiting members ordered by joinedAt
  const waitingSnap = await membersCol
    .where("status", "==", "waiting")
    .orderBy("joinedAt", "asc")
    .get();

  const batch = db.batch();
  const enteringTop: { uid: string; newPos: number; wasPos: number }[] = [];

  let pos = 0;
  for (const doc of waitingSnap.docs) {
    pos += 1;
    const data = doc.data() as MemberDoc;
    const currentPos = data.position ?? Infinity;

    if (currentPos !== pos) {
      batch.set(doc.ref, { position: pos }, { merge: true });
    }

    // Track users who just crossed into top-N
    const wasPos =
      doc.id === changedMemberId
        ? (before?.position ?? Infinity)
        : (currentPos ?? Infinity);

    if (pos <= NOTIFY_TOP_N && wasPos > NOTIFY_TOP_N) {
      enteringTop.push({ uid: doc.id, newPos: pos, wasPos });
    }
  }

  // Update denormalized stats on the queue
  const etaSeconds = waitingSnap.size * avgSrvSeconds;
  const etaMinutes = Math.ceil(etaSeconds / 60);
  const waitLabel =
    etaMinutes >= 60
      ? `${(etaMinutes / 60).toFixed(1)} hr`
      : `${etaMinutes} min`;

  batch.set(
    qRef,
    {
      waitingCount: waitingSnap.size,
      waitTime: waitLabel,
      waitTimeSeconds: etaSeconds,
      lastUpdated: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  await batch.commit();

  return enteringTop;
}

async function notifyEnteringTopN(
  queueId: string,
  enterers: { uid: string; newPos: number }[]
) {
  if (enterers.length === 0) return;

  const ids = enterers.map((e) => e.uid);

  // Query users by docId IN (note: max 10 per query; batch if needed)
  const usersSnap = await db
    .collection("users")
    .where(admin.firestore.FieldPath.documentId(), "in", ids.slice(0, 10))
    .get();

  const messages: Message[] = [];
  usersSnap.forEach((doc) => {
    const token = (doc.data() as any)?.fcmToken;
    if (!token) return;
    const hit = enterers.find((e) => e.uid === doc.id);
    if (!hit) return;

    messages.push({
      token,
      notification: {
        title: "You're almost up!",
        body: `You're now #${hit.newPos} in the queue.`,
      },
      data: { queueId },
    });
  });

  if (messages.length > 0) {
    try {
      await admin.messaging().sendAll(messages);
    } catch (e) {
      console.error("FCM send error:", e);
    }
  }
}

export const onMembersWrite = onDocumentWritten(
  {
    document: "skipit-queues/{queueId}/members/{memberId}",
    region: "europe-west3",
  },
  async (event) => {
    const { queueId, memberId } = event.params as {
      queueId: string;
      memberId: string;
    };

    const before =
      (event.data?.before?.data() as MemberDoc | undefined) ?? undefined;
    const after =
      (event.data?.after?.data() as MemberDoc | undefined) ?? undefined;

    const isCreate = !!after && !before;
    const isDelete = !!before && !after;
    const touchedStatus = (before?.status ?? null) !== (after?.status ?? null);
    const touchedJoin =
      (before?.joinedAt?.toMillis?.() ?? null) !==
      (after?.joinedAt?.toMillis?.() ?? null);

    if (!(isCreate || isDelete || touchedStatus || touchedJoin)) return;

    // show member status + party size in user's memberships subcollection
    const userMembershipRef = db
      .collection("users")
      .doc(memberId)
      .collection("memberships")
      .doc(queueId);

    if (after) {
      if (after.status === "served") {
        await userMembershipRef.delete().catch(() => null);
      } else {
        await userMembershipRef.set(
          {
            queueId,
            status: after.status ?? "waiting",
            joinedAt: after.joinedAt ?? FieldValue.serverTimestamp(),
            position: after.position ?? null,
            partySize: after.partySize ?? 1,
            updatedAt: FieldValue.serverTimestamp(),
          },
          { merge: true }
        );
      }
    } else {
      await userMembershipRef.delete().catch(() => null);
    }

    const enterers = await recomputePositionsAndStats(queueId, memberId, before);

    await notifyEnteringTopN(
      queueId,
      enterers.map((e) => ({ uid: e.uid, newPos: e.newPos }))
    );

    // update average wait time when a member is served
    const becameServed = (after?.status ?? null) === "served" && before?.status !== "served";
    if (becameServed) {
      const joinedAt = after?.joinedAt ?? before?.joinedAt;
      const servedAt = after?.servedAt ?? admin.firestore.Timestamp.now();
      if (joinedAt) {
        const waitSeconds = Math.max(
          0,
          Math.round((servedAt.toMillis() - joinedAt.toMillis()) / 1000)
        );

        const qRef = db.collection("skipit-queues").doc(queueId);
        await db.runTransaction(async (tx) => {
          const snap = await tx.get(qRef);
          const prevAvg =
            (snap.get("averageWaitSeconds") as number | undefined) ??
            DEFAULT_AVG_WAIT_SECONDS;
          const sampleCount = (snap.get("waitSamples") as number | undefined) ?? 0;
          const newCount = sampleCount + 1;
          const newAvg = prevAvg + (waitSeconds - prevAvg) / newCount;
          const ratePerMin = newAvg > 0 ? 60 / newAvg : null;

          tx.set(
            qRef,
            {
              averageWaitSeconds: newAvg,
              waitSamples: newCount,
              lastWaitSeconds: waitSeconds,
              avgServiceRatePerMin: ratePerMin,
              updatedAt: FieldValue.serverTimestamp(),
            },
            { merge: true }
          );
        });
      }
    }
  }
);