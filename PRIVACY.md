# Privacy

MenuMusic does not collect, transmit, sell, or analyze usage data. It has no account, backend, advertising, analytics, or remote crash reporter.

Playback metadata remains on the Mac and is not written to logs. MenuMusic keeps a local playback history with track metadata and timestamps so the user can search, copy, reopen, or explicitly export it. The app communicates locally with Spotify through macOS Automation and with the default output device through Core Audio. Album artwork may be downloaded over HTTPS from the URL supplied by Spotify; no cookies or playback history are sent by MenuMusic.

Preferences are stored locally with `UserDefaults`; playback history is stored in the user's Application Support directory. Removing the application, its preferences, and its Application Support data removes MenuMusic's stored data.
