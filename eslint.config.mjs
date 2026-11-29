import { defineConfig } from "eslint/config";
import obsidianmd from "eslint-plugin-obsidianmd";

export default defineConfig([
  {
    ignores: ["node_modules/", "main.js", "test-vault/"],
  },
  ...obsidianmd.configs.recommended,
  {
    languageOptions: {
      parserOptions: {
        projectService: {
          allowDefaultProject: ["*.mjs"],
        },
        tsconfigRootDir: import.meta.dirname,
      },
    },
  },
  {
    files: ["**/*.ts"],
    rules: {
      "@typescript-eslint/no-empty-function": "error",
      "prefer-object-spread": "error",
      "arrow-body-style": "error",
      "prefer-template": "error",
      "prefer-destructuring": "error",
      "@typescript-eslint/no-dynamic-delete": "error",
    },
  },
]);
