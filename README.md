[![Review Assignment Due Date](https://classroom.github.com/assets/deadline-readme-button-22041afd0340ce965d47ae6ef1cefeee28c7c493a6346c4f15d667ab976d596c.svg)](https://classroom.github.com/a/19BwrNgF)

# Queue Waiter

### Team #102  
**Authors:** Seoyoun Kim (sk190), Elle Kim (ellek3), Andrea Turek (amturek2), Josh Montalvo (jmont49)

---

## Overview

**Queue Waiter** is a lightweight web app that allows users to join restaurant queues virtually — freeing them from physically waiting for a table. Instead of standing in line, users can check their position in real time and receive alerts when it’s almost their turn.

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
- **Framework:** React + TypeScript  
- **Styling:** Tailwind CSS  
- **Routing:** React Router  
- **State Management:** React Query for Firestore listeners  
- **Testing:** React Testing Library / Vitest  
- **Deployment:** Vercel  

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
| **Week 1** | 9/22–9/26 | Setup repo, install dependencies (React, Firebase, Node.js, Docker), choose design theme |
| **Week 2** | 9/29–10/3 | Build login/signup UI, connect Firebase Auth |
| **Week 3** | 10/4–10/9 | Implement queue creation and Firestore integration |
| **Week 4** | 10/13–10/17 | Build “Discover” page with popular and searchable queues |
| **Week 5** | 10/20–10/24 | Add queue detail/favorites page and backend support |
| **Week 6** | 10/27–10/31 | Implement live-updating queue tracking and timing |
| **Week 7** | 11/3–11/7 | Add on-screen notifications and backend notification service |
| **Week 8** | 11/10–11/14 | Build analytics page (charts and metrics) |
| **Week 9** | 11/17–11/21 | Implement friends page and queue sharing |
| **Week 10** | 12/1–12/5 | Add “Near Me” feature using geolocation APIs |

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
| Docker or setup issues | Ask mentors for help and reference documentation/tutorials |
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
| Frontend | React, TypeScript, Tailwind CSS, React Router |
| Backend | Firebase (Auth, Firestore, Cloud Functions, Cloud Messaging) |
| DevOps | Docker, Vercel |
| Testing | React Testing Library, Vitest |
| Collaboration | GitHub, Google Docs |
</details>

---

<details>
<summary><strong>Getting Started</strong></summary>

### Prerequisites
- Node.js ≥ 18  
- npm or yarn  
- Firebase account  
- Docker (optional for containerized setup)

### Setup
```bash
# Clone repository
git clone https://github.com/<your-org>/queue-waiter.git

# Install dependencies
npm install

# Start development server
npm run dev
