# Queue Waiter

### Team #102  
**Authors:** Seoyoun Kim (sk190), Elle Kim (ellek3), Andrea Turek (amturek2), Josh Montalvo (jmont49)

---

## Overview

**Queue Waiter** is a lightweight mobile app that allows users to join restaurant queues virtually — freeing them from physically waiting for a table. Instead of standing in line, users can check their position in real time and receive alerts when it’s almost their turn.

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
6. Receive real-time notifications when it’s almost your turn  
7. View queue history and analytics (average wait time, visits, etc.)  
8. Share or transfer queue spots with friends  
9. Customize notification preferences  

</details>

---

<details>
<summary><strong>System Architecture</strong></summary>

### Frontend
- **Framework:** Flutter (Dart)  
- **Navigation:** go_router  
- **Styling/UI:** Material 3 (custom theming)  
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
<summary><strong>Project Timeline</strong></summary>

| **Week** | **Dates** | **Tasks** |
|-----------|------------|-----------|
| **Week 1** | 10/6–10/10 | Setup repo, install dependencies (Flutter, Firebase), choose design theme |
| **Week 2** | 10/13–10/17 | Build login/signup UI, connect Firebase Auth |
| **Week 3** | 10/20–10/24 | Implement queue creation and Firestore integration |
| **Week 4** | 10/27–10/31 | Build “Discover” page with popular and searchable queues |
| **Week 5** | 11/3–11/7 | Add queue detail/favorites page and backend support |
| **Week 6** | 11/10–11/14 | Implement live-updating queue tracking and timing |
| **Week 7** | 11/17–11/21 | Add on-screen notifications and backend notification service |
| **Week 8** | 12/1–12/5 | Build analytics page (charts and metrics) |
| **Week 9** | 12/8–12/12 | Implement friends page and queue sharing |
| **Week 10** | 12/15–12/19 | Add “Near Me” feature using geolocation APIs |

*Core functionality is completed early (Weeks 1–6), with additional features (friends, location) added if time allows.*

</details>

---

<details>
<summary><strong>Potential Risks and Mitigation</strong></summary>

| **Risk** | **Mitigation Strategy** |
|-----------|--------------------------|
| Uneven workload (frontend-heavy) | Encourage collaboration and paired work sessions |
| Time estimation errors | Use timeboxing early to refine future estimates |
| API limitations or costs | Use free, public APIs and adjust features as needed |
| Setup or build issues | Use official Flutter/Firebase docs and ask mentors for help |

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