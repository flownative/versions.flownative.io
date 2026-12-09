# versions.flownative.io
Software versions

## Automatic version updates

The workflow `.github/workflows/update-versions.yaml` opens a pull request
whenever an image listed in `version-sources.yaml` carries a new version in its
label `org.opencontainers.image.version`. It runs when an image build sends a
`repository_dispatch` of type `image-built`, and once a day for all images.

To track another image:

1. Add a source with its channels and images to `version-sources.yaml`.
2. In the build workflow of the image, after the push, add:

   ```yaml
   - name: Notify versions.flownative.io
     uses: peter-evans/repository-dispatch@v4
     with:
       token: ${{ secrets.FLOWNATIVE_BOT_TOKEN }}
       repository: flownative/versions.flownative.io
       event-type: image-built
       client-payload: '{"source": "<source>"}'
   ```
3. Make sure the repository of the image can use the organization secret
   `FLOWNATIVE_BOT_TOKEN`. The secret is only shared with selected
   repositories. Check with:

   ```bash
   gh api repos/flownative/<repository>/actions/organization-secrets --jq '.secrets[].name'
   ```

   If it is missing, an organization owner adds the repository under the
   repository access of the secret.
