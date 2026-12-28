# Security Policy

## Supported Versions

Only the latest release of Slotnr is supported. We encourage all users to keep
Slotnr updated to the latest version.

| Version | Supported |
| --- | --- |
| Latest release | Yes |
| Previous releases | No |

## Reporting a Vulnerability

Please report security vulnerabilities privately through GitHub:

[Report a vulnerability](https://github.com/suriyaprakhash/slotnr/security/advisories/new)

Please include:

- A description of the vulnerability
- Steps to reproduce it
- The expected and actual behavior
- Relevant macOS and Slotnr versions
- Logs, screenshots, or proof-of-concept code, when available

Do not report security vulnerabilities in public GitHub issues.

We will review the report, assess its impact, and work on a fix for the latest
release when appropriate. We will coordinate disclosure and credit with the
reporter when possible.

## Security Practices

- Slotnr uses the macOS Accessibility API only to discover and move application
  windows.
- Downloaded Sparkle updates are verified using EdDSA signatures.
- Analytics collection can be disabled in
  **Settings → Privacy & Analytics**.
- Signing credentials and the Sparkle private key are not stored in this
  repository.
- Release builds use a Developer ID signature and are notarized.
