# Security policy

## Reporting a vulnerability

Report it privately through [GitHub's private vulnerability reporting](https://github.com/Oazzies/MangaBaka-App/security/advisories/new). Never open a public issue for it.

Include the app version, the platform, and the steps to reproduce. If the problem is in the MangaBaka service rather than this app (the website, `api.mangabaka.org` or its sign-in), report it to the MangaBaka team on [Discord](https://mangabaka.org/discord) as well.

You'll get a reply as soon as the maintainer can look at it. Please give us a reasonable time to ship a fix before you disclose anything publicly.

## Supported versions

Only the latest release gets security fixes.

## Scope

In scope: this repository, the app builds published on its [releases page](https://github.com/Oazzies/MangaBaka-App/releases), and its store listings. Particularly:

- how OAuth tokens are stored and sent
- deep links and links opened from the app
- the update download and install flow
- anything that leaks personal data into logs or other apps
