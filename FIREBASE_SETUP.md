# Firebase Setup Instructions

## Step 0: Upgrade Node.js (if needed)

Firebase CLI requires Node.js >=20.0.0. Check your version:
```powershell
node --version
```

If you have Node.js < 20.0.0, upgrade it:

**Option 1: Download from nodejs.org (Recommended)**
1. Go to https://nodejs.org/
2. Download the LTS version (v20.x or v22.x)
3. Run the installer (it will upgrade your existing Node.js)

**Option 2: Using Chocolatey (if installed)**
```powershell
choco upgrade nodejs
```

After upgrading, verify:
```powershell
node --version
```

## Step 1: Install Firebase CLI

Install Firebase CLI (required for flutterfire configure):

**Windows:**
```powershell
npm install -g firebase-tools
```

Or download from: https://firebase.google.com/docs/cli#install_the_firebase_cli

## Step 2: Login to Firebase

```powershell
firebase login
```

## Step 3: Configure Firebase for Flutter

```powershell
flutterfire configure
```

This will:
- Detect your Flutter project
- Let you select/create a Firebase project
- Generate `lib/firebase_options.dart` with your configuration
- Download platform-specific config files

## Step 4: Enable Authentication in Firebase Console

1. Go to https://console.firebase.google.com
2. Select your project
3. Go to **Authentication** > **Sign-in method**
4. Enable **Email/Password** authentication
5. Create a test user with:
   - Email: `admin@alibaba.com`
   - Password: `alibaba1234`

## Step 5: Test the App

After configuration, the app should work with Firebase Authentication!

---

**Note:** The app is currently set up to use Firebase Authentication. Once you run `flutterfire configure`, the `lib/firebase_options.dart` file will be generated and everything will work automatically.
