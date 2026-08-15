package com.android.machanTAXI

import io.flutter.embedding.android.FlutterActivity

import android.os.Bundle

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (!isTaskRoot && intent.hasCategory(android.content.Intent.CATEGORY_LAUNCHER) &&
            intent.action == android.content.Intent.ACTION_MAIN
        ) {
            finish()
            return
        }
    }
}
