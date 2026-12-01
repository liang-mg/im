package io.openim;

import android.content.Context;
import android.content.Intent;

import androidx.annotation.NonNull;

import io.flutter.embedding.android.FlutterFragmentActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;

public class MainActivity extends FlutterFragmentActivity {
    private static final String PUSH_CHANNEL = "com.openim.app/push";

    @Override
    public void configureFlutterEngine(@NonNull FlutterEngine flutterEngine) {
        super.configureFlutterEngine(flutterEngine);
        bindChannel(flutterEngine, getApplicationContext());
    }

    private void bindChannel(FlutterEngine engine, Context appContext) {
        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), PUSH_CHANNEL)
                .setMethodCallHandler((call, result) -> {
                    if ("bringToFront".equals(call.method)) {
                        bringToFront(appContext);
                        result.success(true);
                    } else {
                        result.notImplemented();
                    }
                });
    }

    private void bringToFront(Context context) {
        Intent intent = new Intent(context, MainActivity.class);
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK
                | Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
                | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        context.startActivity(intent);
    }
}
