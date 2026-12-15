/**
 * One-off idempotent dev seed script for Firebase Auth + Firestore.
 * Uses GOOGLE_APPLICATION_CREDENTIALS (never hardcode or commit service account keys).
 *
 * Usage:
 *   npm install firebase-admin
 *   set GOOGLE_APPLICATION_CREDENTIALS=path\to\service-account.json
 *   node scripts/seed_doctor_hospital.mjs
 *
 * Cleanup:
 *   node scripts/seed_doctor_hospital.mjs --cleanup
 */

import fs from 'node:fs';
import { initializeApp, applicationDefault } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, FieldValue } from 'firebase-admin/firestore';

const credPath = process.env.GOOGLE_APPLICATION_CREDENTIALS;
if (!credPath) {
  console.error('Error: GOOGLE_APPLICATION_CREDENTIALS env var is not set.');
  process.exit(1);
}
if (!fs.existsSync(credPath)) {
  console.error(`Error: Service account file not found at: ${credPath}`);
  console.error('Download it from Firebase Console -> Project Settings -> Service Accounts -> Generate new private key.');
  process.exit(1);
}

initializeApp({
  credential: applicationDefault(),
});

const auth = getAuth();
const db = getFirestore();

const DOCTOR_SEED = {
  email: 'Draskanksha@gmail.com',
  password: '123456',
  displayName: 'Dr Akanksha Tiwri',
};

const HOSPITAL_SEED = {
  email: 'shradhahospital@gmaiil.com',
  password: '123456',
  displayName: 'Sradha Hospital',
};

async function ensureAuthUser({ email, password, displayName }) {
  try {
    const existing = await auth.getUserByEmail(email);
    console.log(`Reusing existing Auth user for ${email}: ${existing.uid}`);
    return existing;
  } catch (err) {
    if (err.code !== 'auth/user-not-found') throw err;
    const created = await auth.createUser({
      email,
      password,
      displayName,
      emailVerified: true,
    });
    console.log(`Created Auth user for ${email}: ${created.uid}`);
    return created;
  }
}

async function seed() {
  const doctorUser = await ensureAuthUser(DOCTOR_SEED);
  const hospitalUser = await ensureAuthUser(HOSPITAL_SEED);

  const doctorUid = doctorUser.uid;
  const hospitalUid = hospitalUser.uid;

  // 1. users/{uid} role documents
  await db.collection('users').doc(doctorUid).set(
    {
      username: DOCTOR_SEED.displayName,
      email: DOCTOR_SEED.email,
      avatarUrl: '',
      role: 'doctor',
      onboardingCompleted: true,
      isSeedData: true,
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  await db.collection('users').doc(hospitalUid).set(
    {
      username: HOSPITAL_SEED.displayName,
      email: HOSPITAL_SEED.email,
      avatarUrl: '',
      role: 'hospital',
      onboardingCompleted: true,
      isSeedData: true,
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  // 2. hospitals/{uid}
  await db.collection('hospitals').doc(hospitalUid).set(
    {
      name: HOSPITAL_SEED.displayName,
      email: HOSPITAL_SEED.email,
      city: 'Indore',
      address: '14, AB Road, Vijay Nagar, Indore, Madhya Pradesh 452010',
      lat: 22.7533,
      lng: 75.8937,
      phone: '+91 731 4001234',
      specialties: ['Gynecology', 'PCOS Care', 'Fertility', 'Maternity'],
      timings: 'Mon–Sat · 9:00 AM – 8:00 PM',
      facilities: ['Ultrasound', 'Pathology Lab', 'Pharmacy', '24x7 Care'],
      rating: 4.7,
      isVerified: true,
      isActive: true,
      logoUrl: '',
      doctorIds: [doctorUid],
      isSeedData: true,
      createdAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  // 3. doctors/{uid} matching Doctor.fromFirestore / Doctor.toMap schema
  await db.collection('doctors').doc(doctorUid).set(
    {
      name: DOCTOR_SEED.displayName,
      specialization: 'Gynecologist / PCOS Specialist',
      specializations: ['Gynecologist', 'PCOS Specialist'],
      qualifications: ['MBBS', 'MD'],
      experience: '8 years',
      languages: ['Hindi', 'English'],
      consultationFee: 500,
      rating: 4.7,
      reviewCount: 24,
      consultationsCount: 120,
      about:
        'Experienced Gynecologist and PCOS Specialist in Indore focusing on hormonal balance, cycle health, and compassionate women-centered care.',
      availability: 'Online & In-Person',
      mode: 'offline',
      availableDays: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'],
      timeSlots: ['10:00 AM', '11:00 AM', '04:00 PM', '05:00 PM'],
      availabilitySlots: [
        { day: 'Mon', start: '10:00 AM', end: '01:00 PM', mode: 'both' },
        { day: 'Wed', start: '04:00 PM', end: '07:00 PM', mode: 'both' },
        { day: 'Fri', start: '10:00 AM', end: '01:00 PM', mode: 'online' },
      ],
      clinicName: HOSPITAL_SEED.displayName,
      clinicLocation: '14, AB Road, Vijay Nagar, Indore, MP',
      hospitalId: hospitalUid,
      distanceKm: 2.4,
      lat: 22.7533,
      lng: 75.8937,
      photoUrl: '',
      gender: 'Female',
      showGender: true,
      isVerified: true,
      isActive: true,
      isApproved: true,
      isSeedData: true,
      createdAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  console.log('\nSeed complete!');
  console.log(`Doctor UID:   ${doctorUid} -> doctors/${doctorUid}, users/${doctorUid}`);
  console.log(`Hospital UID: ${hospitalUid} -> hospitals/${hospitalUid}, users/${hospitalUid}`);
}

async function cleanup() {
  for (const col of ['doctors', 'hospitals', 'users']) {
    const snap = await db.collection(col).where('isSeedData', '==', true).get();
    for (const doc of snap.docs) {
      await doc.ref.delete();
      console.log(`Deleted ${col}/${doc.id}`);
    }
  }

  for (const email of [DOCTOR_SEED.email, HOSPITAL_SEED.email]) {
    try {
      const user = await auth.getUserByEmail(email);
      await auth.deleteUser(user.uid);
      console.log(`Deleted Auth user ${email} (${user.uid})`);
    } catch (err) {
      if (err.code !== 'auth/user-not-found') throw err;
    }
  }
  console.log('Cleanup complete.');
}

if (process.argv.includes('--cleanup')) {
  cleanup().catch((e) => {
    console.error(e);
    process.exit(1);
  });
} else {
  seed().catch((e) => {
    console.error(e);
    process.exit(1);
  });
}
