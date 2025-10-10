import React from "react";
import "./LoginForm.css";

export default function LoginForm() {
  return (
    // container for the page
    <div className="login-page">
      <div className="scene">
        <div className="blob b1" />
        <div className="blob b2" />
        <div className="blob b3" />
      </div>
      {/* this is the main login box  */}
      <main>
        <section className="card" aria-labelledby="title">
          <div className="logo-wrap">
            <div className="logo">
              <img alt="SkipIt Logo" src="./src/assets/logo-black-white.png" />
            </div>
          </div>
          <h1 id="title">Welcome back</h1>
          <p className="sub">Sign in to manage your place in line</p>
          {/* template of a form -> we havent connected to anything backend yet  */}
          <form onSubmit={(e) => e.preventDefault()}>
            <div>
              <label htmlFor="email">Email</label>
              <div className="field">
                {/* makes it so html automatically checks for an @ sign and validity  */}
                <input
                  id="email"
                  name="email"
                  type="email"
                  placeholder="username@email.com"
                  required
                />
              </div>
            </div>

            <div>
              {/* temp forgot password link */}
              <label htmlFor="password">Password</label>
              <div className="field">
                <input
                  id="password"
                  name="password"
                  type="password"
                  placeholder="••••••••"
                  required
                />
              </div>
            </div>

            <div className="hint">
              <a href="#">Forgot password?</a>
            </div>

            <div className="cta">
              <button className="btn btn-primary" type="submit">
                Sign in
              </button>
            </div>
          </form>
          {/* temp register link - not working */}
          <p className="foot">
            Don’t have an account? <a href="#">Register for free</a>
          </p>
        </section>
      </main>
    </div>
  );
}
