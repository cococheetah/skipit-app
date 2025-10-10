import LoginForm from "../components/LoginForm";

export default function LoginPage() {
  return (
    <div className="min-h-screen flex items-center justify-center bg-gradient-to-br from-indigo-500 via-purple-500 to-pink-500 p-6">
      <LoginForm
        onSubmit={(email, password) => {
          console.log("Login attempt:", { email, password });
        }}
      />
    </div>
  );
}
