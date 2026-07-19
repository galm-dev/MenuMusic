# Privacy

MenuMusic does not collect, sell, or analyze usage data. It has no MenuMusic account, backend, advertising, analytics, or remote crash reporter. Connecting a Spotify account for the optional Like control sends requests directly from the Mac to Spotify.

Playback metadata remains on the Mac and is not written to logs. MenuMusic keeps a local playback history with track metadata and timestamps so the user can search, copy, reopen, or explicitly export it. The app communicates locally with Spotify through macOS Automation and with the default output device through Core Audio. Album artwork may be downloaded over HTTPS from the URL supplied by Spotify; no cookies or playback history are sent by MenuMusic.

If the user enables the optional Spotify account connection, MenuMusic uses OAuth 2.0 with PKCE and requests only permission to read and modify items in Your Library. It sends the current Spotify item identifier directly to Spotify Web API when checking, saving, or removing that item. The Spotify Client ID is stored in local preferences, the temporary PKCE session expires after ten minutes, and OAuth access and refresh tokens are stored in the macOS Keychain. Disconnecting Spotify from MenuMusic removes its stored OAuth credential.

Preferences are stored locally with `UserDefaults`; playback history is stored in the user's Application Support directory; Spotify OAuth credentials are stored in Keychain. Removing the application, its preferences, its Application Support data, and its Keychain item removes MenuMusic's stored data.
