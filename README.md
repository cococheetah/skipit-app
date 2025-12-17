# SkipIt

### Team #102  
**Authors:** Seoyoun Kim (sk190), Elle Kim (ellek3), Andrea Turek (amturek2), Josh Montalvo (jmont49)

---

## Overview

**SkipIt** is a lightweight mobile app that allows users to join and manage queues virtually, eliminating the need to wait in physical lines at restaurants, office hours, or other service-based locations. 

The app provides users with real-time queue analytics, including estimated wait time, average time per queue position, and current queue length, allowing them to make more informed decisions about where and when to join a queue. 

Business can create and manage official queues, while users can explore new queues and favorite frequently visited locations for quick access. 

The app’s goal is to make waiting time productive and stress-free by turning it into something users can manage remotely.

---

<details>
<summary><strong>Features</strong></summary>

### Core Functionality
1. User authentication (login/signup)  
2. Browse and search from popular queue options  
3. Save favorite queues  
4. Request to start a new queue  
5. Monitor queue position and time estimates  
6. View queue history and analytics (average wait time, visits, etc.)  

</details>

---

<details>
<summary><strong>System Architecture</strong></summary>
<img width="651" height="407" alt="image" src="https://github.com/user-attachments/assets/61fd4acf-ee11-4800-aa6a-9147e715691d" />


### Frontend
- **Framework:** Flutter (Dart)  
- **Navigation:** go_router  
- **Styling/UI:** Material 3 with custom theming 
- **Platforms:** iOS, Android (Flutter Web optional)  
- **Testing:** flutter_test  
- **Development:** Android Studio, VS Code, or Xcode  

### Backend
- **Platform:** Firebase (Serverless architecture)  
- **Services Used:**  
  - **Firebase Auth:** Handles user authentication (email/password, SSO planned)  
  - **Firestore:** Real-time database for queues and user profiles  
  - **Cloud Functions:** Automates queue analytics and notifications  
  - **Cloud Messaging:** Push notifications for queue updates  

### Data Model
- **Queues**
  - `queueID`, `name`, `location`, `category`, `isOpen`, `ownerID`, `avgServiceTime`, etc.  
- **Users**
  - `uid`, `username`, `favorites`, `notificationSettings`, etc.  
- **Analytics**
  - Nightly cloud functions aggregate average wait times and user histories.  

</details>

---

<details>
<summary><strong>Team Roles</strong></summary>

| **Member** | **Role** |
|-------------|-----------|
| Andrea Turek | Frontend |
| Elle Kim | Frontend |
| Josh Montalvo | Backend |
| Seoyoun Kim | Backend |

</details>

---

<details>
<summary><strong>Tech Stack</strong></summary>

| **Category** | **Tools** |
|---------------|-----------|
| Frontend | Flutter (Dart), go_router, Material 3 |
| Backend | Firebase (Auth, Firestore, Cloud Functions, Cloud Messaging) |
| DevOps | GitHub Actions (CI), fastlane (optional for deployment) |
| Testing | flutter_test |
| Collaboration | GitHub, Google Docs |

</details>

---

<details>
<summary><strong>Getting Started</strong></summary>

### Prerequisites
- Flutter SDK (stable channel)  
- Android Studio / Xcode / VS Code  
- Firebase project credentials  

### Setup
```bash
# Clone repository
git clone https://github.com/CS222-UIUC/fa25-fa25-team102.git
cd fa25-fa25-team102/apps/mobile-flutter

# Install dependencies
flutter pub get

# (Optional) Configure Firebase for your platforms
dart pub global activate flutterfire_cli
flutterfire configure --project <YOUR_FIREBASE_PROJECT_ID> --platforms ios,android

# Run app
flutter run
```
</details>
