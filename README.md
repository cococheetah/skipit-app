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
| **Week 1** | 10/6–10/10 | Setup repo, install dependencies (React, Firebase, Node.js, Docker), choose design theme |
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
git clone https://github.com/CS222-UIUC/fa25-fa25-team102.git

# Install dependencies
npm install

# Start development server
npm run dev
```
</details>

---

<details>
<summary><strong>Original React + Typescript + Vite Template (for reference) </strong></summary>
# React + TypeScript + Vite

This template provides a minimal setup to get React working in Vite with HMR and some ESLint rules.

Currently, two official plugins are available:

- [@vitejs/plugin-react](https://github.com/vitejs/vite-plugin-react/blob/main/packages/plugin-react) uses [Babel](https://babeljs.io/) (or [oxc](https://oxc.rs) when used in [rolldown-vite](https://vite.dev/guide/rolldown)) for Fast Refresh
- [@vitejs/plugin-react-swc](https://github.com/vitejs/vite-plugin-react/blob/main/packages/plugin-react-swc) uses [SWC](https://swc.rs/) for Fast Refresh

## React Compiler

The React Compiler is not enabled on this template because of its impact on dev & build performances. To add it, see [this documentation](https://react.dev/learn/react-compiler/installation).

## Expanding the ESLint configuration

If you are developing a production application, we recommend updating the configuration to enable type-aware lint rules:

```js
export default defineConfig([
  globalIgnores(['dist']),
  {
    files: ['**/*.{ts,tsx}'],
    extends: [
      // Other configs...

      // Remove tseslint.configs.recommended and replace with this
      tseslint.configs.recommendedTypeChecked,
      // Alternatively, use this for stricter rules
      tseslint.configs.strictTypeChecked,
      // Optionally, add this for stylistic rules
      tseslint.configs.stylisticTypeChecked,

      // Other configs...
    ],
    languageOptions: {
      parserOptions: {
        project: ['./tsconfig.node.json', './tsconfig.app.json'],
        tsconfigRootDir: import.meta.dirname,
      },
      // other options...
    },
  },
])
```

You can also install [eslint-plugin-react-x](https://github.com/Rel1cx/eslint-react/tree/main/packages/plugins/eslint-plugin-react-x) and [eslint-plugin-react-dom](https://github.com/Rel1cx/eslint-react/tree/main/packages/plugins/eslint-plugin-react-dom) for React-specific lint rules:

```js
// eslint.config.js
import reactX from 'eslint-plugin-react-x'
import reactDom from 'eslint-plugin-react-dom'

export default defineConfig([
  globalIgnores(['dist']),
  {
    files: ['**/*.{ts,tsx}'],
    extends: [
      // Other configs...
      // Enable lint rules for React
      reactX.configs['recommended-typescript'],
      // Enable lint rules for React DOM
      reactDom.configs.recommended,
    ],
    languageOptions: {
      parserOptions: {
        project: ['./tsconfig.node.json', './tsconfig.app.json'],
        tsconfigRootDir: import.meta.dirname,
      },
      // other options...
    },
  },
])

```
</details>
