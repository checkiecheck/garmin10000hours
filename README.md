# garmin10000hours

## Copilot development environment

The Copilot setup workflow installs Java 17, Connect IQ SDK 9.2.0, device
definitions, and Pillow, and generates the launcher icon. It takes effect
for Copilot sessions after the workflow is merged into the default branch.
The SDK version should match `.github/workflows/build.yml`.

To run the same strict type check as CI, generate a temporary signing key:

```sh
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:4096 -out /tmp/connectiq-test-key.pem
openssl pkcs8 -topk8 -inform PEM -outform DER -in /tmp/connectiq-test-key.pem -out /tmp/connectiq-test-key.der -nocrypt
monkeyc -f monkey.jungle -d fenix7pro -o /tmp/typecheck.prg -y /tmp/connectiq-test-key.der -l 2
```

The temporary key is for build validation only, not for sideloading.