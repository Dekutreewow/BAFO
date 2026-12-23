# Releasing BAFO for WoW Forever

1. Test in game. Before the first release, check that CurseForge project 1751227 has no other automatic uploader enabled.
2. Set the same version in BAFO.toc and BAFO_Camelot.toc. Add a matching heading at the top of CHANGELOG.md. Use a version like `11.5.0-beta.1` for a beta or `11.5.0` for a stable release.
3. Review the changes in GitHub Desktop, commit to main and push. Check **Actions → Package BAFO**. A push to main or a manual run checks the ZIP and secret presence without releasing.
4. Only when ready to publish, create and push a new tag matching the version with a leading `v`, such as `v11.5.0-beta.1`. This publishes to GitHub and CurseForge. Never reuse a published tag.
5. Check the upload log, the GitHub release ZIP and the CurseForge Files page. Verify the Forever game version and release type. Test the downloaded ZIP in game.

Keep the CurseForge token in the GitHub Actions repository secret `CURSEFORGE_API_TOKEN`. A passing preview cannot verify that CurseForge will accept the token.
