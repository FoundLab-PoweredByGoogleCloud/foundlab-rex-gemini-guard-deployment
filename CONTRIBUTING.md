# Contributing to REX Gemini Guard

We welcome contributions to improve the security and efficiency of the REX Gemini Guard proxy.

## Development Workflow

1.  **Fork** the repository.
2.  **Clone** your fork locally.
3.  Create a **feature branch**: `git checkout -b feature/my-new-feature`.
4.  Make your changes and **commit**: `git commit -m 'Add some feature'`.
5.  **Push** to the branch: `git push origin feature/my-new-feature`.
6.  Submit a **Pull Request**.

## Guidelines

*   **Security First**: Ensure no sensitive data is logged or persisted.
*   **Zero-Persistence**: Maintain the architectural guarantee of zero-persistence storage.
*   **Testing**: Add unit tests for new logic in `test/`. Run tests with `npm test`.
*   **Formatting**: Follow the existing code style (TypeScript/Terraform).

## Reporting Issues

Please use the GitHub Issues tab to report bugs or request features. Do not report security vulnerabilities publicly; see `SECURITY.md`.
