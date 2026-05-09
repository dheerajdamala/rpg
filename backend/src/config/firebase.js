const admin = require('firebase-admin');
const { logger } = require('./logger');

let db, rtdb, storage;

const initFirebase = () => {
  if (admin.apps.length === 0) {
    admin.initializeApp({
      credential: admin.credential.cert({
        projectId: process.env.FIREBASE_PROJECT_ID,
        clientEmail: process.env.FIREBASE_CLIENT_EMAIL,
        privateKey: process.env.FIREBASE_PRIVATE_KEY?.replace(/\\n/g, '\n'),
      }),
      databaseURL: `https://${process.env.FIREBASE_PROJECT_ID}-default-rtdb.firebaseio.com`,
    });
    logger.info('✅ Firebase Admin initialized');
  }

  db = admin.firestore();
  rtdb = admin.database();
  storage = admin.storage();
};

initFirebase();

module.exports = { admin, db, rtdb, storage };
