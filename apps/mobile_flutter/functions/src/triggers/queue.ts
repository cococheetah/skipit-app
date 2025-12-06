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

async function recomputePositionsAndStats(
  queueId: string,
  changedMemberId?: string,
  before?: MemberDoc
) {
  const qRef = db.collection("skipit-queues").doc(queueId);
  const membersCol = qRef.collection("members");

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
  batch.set(
    qRef,
    {
      waitingCount: waitingSnap.size,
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

  const before = (event.data?.before?.data() as MemberDoc | undefined) ?? undefined;
  const after = (event.data?.after?.data() as MemberDoc | undefined) ?? undefined;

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
  }
);
