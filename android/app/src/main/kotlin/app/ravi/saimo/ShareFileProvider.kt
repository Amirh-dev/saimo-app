package app.ravi.saimo

import androidx.core.content.FileProvider

/** Our own FileProvider class, so it never merges with a plugin's provider. */
class ShareFileProvider : FileProvider()
