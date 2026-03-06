# Security Policy

## Supported Versions

| Version | Supported |
| ------- | ------------------ |
| 1.0.x   | :white_check_mark: |
| < 1.0   | :x:                |

## Reporting a Vulnerability

**DO NOT** report security vulnerabilities via public GitHub issues.

Please email security reports to **security@foundlab.com.br**.

## Zero-Persistence Guarantees

This project follows a strict "Zero-Persistence" architecture to ensure user data is not stored on disk or logs.
*   No database writes except the immutable audit ledger (hash only).
*   No file system writes (ephemeral `/tmp` blocked or monitored).
*   No full request/response logging (body/prompt redacted).
*   KMS signing ensures integrity.
