# Security

Please report a security problem privately, with [Report a vulnerability](https://github.com/lookastraybug/dibs/security/advisories/new), not in an issue. Say what you found and how to make it happen.

Dibs runs only on your Mac. It downloads its speech models from Hugging Face over HTTPS, and checks the DiCoW model files against fixed SHA-256 fingerprints before using them. It installs only updates signed with the Dibs update key.
