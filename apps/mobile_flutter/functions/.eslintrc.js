module.exports = {
  root: true,
  parser: "@typescript-eslint/parser",
  parserOptions: { project: ['tsconfig.json'], tsconfigRootDir: __dirname },
  plugins: ["@typescript-eslint"],
  extends: [
    'eslint:recommended',
    'plugin:@typescript-eslint/recommended',
  ],
  rules: {
    'object-curly-spacing': ['off'],
    'max-len': ['warn', { code: 120, ignoreStrings: true, ignoreTemplateLiterals: true }],
    '@typescript-eslint/no-non-null-assertion': 'off',
    'arrow-parens': ['error', 'always'],
  },
};
