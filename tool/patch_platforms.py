#!/usr/bin/env python3
"""
Run once, after:  flutter create --org com.drdanxd --project-name butterflies --platforms ios,android .
It adds the permissions and build settings Butterflies needs:
  iOS:      microphone + speech permission text, iOS 14 minimum, app name
  Android:  microphone, notifications, boot receiver, speech service query,
            Java 17 + desugaring (needed by flutter_local_notifications)
Safe to run twice.
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
done, notes = [], []


def edit(path, fn, label):
    p = ROOT / path
    if not p.exists():
        notes.append(f"missing {path} (did flutter create run?)")
        return
    old = p.read_text()
    new = fn(old)
    if new != old:
        p.write_text(new)
        done.append(label)


# ---------------- iOS ----------------
PLIST_KEYS = {
    "NSMicrophoneUsageDescription": "Butterflies listens while you talk about the people in your life.",
    "NSSpeechRecognitionUsageDescription": "Butterflies turns what you say into text so it can remember people for you.",
    "NSContactsUsageDescription": "Butterflies shows your contacts one at a time so you can keep the people who matter. Only the people you keep are saved.",
}


def plist(s):
    for k, v in PLIST_KEYS.items():
        if f"<key>{k}</key>" not in s:
            s = s.replace("<dict>", f"<dict>\n\t<key>{k}</key>\n\t<string>{v}</string>", 1)
    s = re.sub(r"(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)", r"\1Butterflies\2", s)
    return s


edit("ios/Runner/Info.plist", plist, "iOS permissions")


def podfile(s):
    s = re.sub(r"^#?\s*platform :ios, '[\d.]+'", "platform :ios, '14.0'", s, flags=re.M)
    if "platform :ios" not in s:
        s = "platform :ios, '14.0'\n" + s
    return s


edit("ios/Podfile", podfile, "iOS 14 in Podfile")
edit(
    "ios/Runner.xcodeproj/project.pbxproj",
    lambda s: re.sub(r"IPHONEOS_DEPLOYMENT_TARGET = 1[0-3]\.\d;", "IPHONEOS_DEPLOYMENT_TARGET = 14.0;", s),
    "iOS 14 in Xcode project",
)


def appdelegate(s):
    if "UNUserNotificationCenter" in s:
        return s
    m = re.search(r"didFinishLaunchingWithOptions[^{]*\{\n", s)
    if not m:
        notes.append("AppDelegate: add UNUserNotificationCenter delegate by hand (README step 5)")
        return s
    line = "    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate\n"
    s = s[: m.end()] + line + s[m.end():]
    if "import UserNotifications" not in s:
        s = s.replace("import UIKit", "import UIKit\nimport UserNotifications", 1)
    return s


edit("ios/Runner/AppDelegate.swift", appdelegate, "iOS foreground notifications")

# ---------------- Android ----------------
PERMS = [
    "android.permission.INTERNET",
    "android.permission.RECORD_AUDIO",
    "android.permission.READ_CONTACTS",
    "android.permission.POST_NOTIFICATIONS",
    "android.permission.RECEIVE_BOOT_COMPLETED",
]
RECEIVERS = """
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
"""
QUERY = """        <intent>
            <action android:name="android.speech.RecognitionService" />
        </intent>
"""


def manifest(s):
    for p in PERMS:
        if p not in s:
            s = re.sub(r"(<manifest[^>]*>)", rf'\1\n    <uses-permission android:name="{p}"/>', s, count=1)
    if "ScheduledNotificationReceiver" not in s:
        s = s.replace("</application>", RECEIVERS + "    </application>", 1)
    if "android.speech.RecognitionService" not in s:
        if "<queries>" in s:
            s = s.replace("<queries>", "<queries>\n" + QUERY, 1)
        else:
            s = s.replace("</manifest>", "    <queries>\n" + QUERY + "    </queries>\n</manifest>", 1)
    s = re.sub(r'android:label="[^"]*"', 'android:label="Butterflies"', s, count=1)
    return s


edit("android/app/src/main/AndroidManifest.xml", manifest, "Android permissions")


def gradle_kts(s):
    if "isCoreLibraryDesugaringEnabled" not in s:
        s = re.sub(r"compileOptions\s*\{", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", s, count=1)
    s = re.sub(r"JavaVersion\.VERSION_1[1-6]|JavaVersion\.VERSION_1_8", "JavaVersion.VERSION_17", s)
    s = re.sub(r'jvmTarget = "?[^"\n]*"?', "jvmTarget = JavaVersion.VERSION_17.toString()", s)
    s = re.sub(r"compileSdk = [^\n]+", "compileSdk = maxOf(flutter.compileSdkVersion, 36)", s, count=1)
    if "desugar_jdk_libs" not in s:
        s += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
    return s


def gradle_groovy(s):
    if "coreLibraryDesugaringEnabled" not in s:
        s = re.sub(r"compileOptions\s*\{", "compileOptions {\n        coreLibraryDesugaringEnabled true", s, count=1)
    s = re.sub(r"JavaVersion\.VERSION_1_8|JavaVersion\.VERSION_1[1-6]", "JavaVersion.VERSION_17", s)
    if "desugar_jdk_libs" not in s:
        s += "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n}\n"
    return s


if (ROOT / "android/app/build.gradle.kts").exists():
    edit("android/app/build.gradle.kts", gradle_kts, "Android desugaring + Java 17")
else:
    edit("android/app/build.gradle", gradle_groovy, "Android desugaring + Java 17")


def agp(s):
    def bump(m):
        cur = tuple(int(x) for x in m.group(2).split("."))
        return m.group(1) + ("8.11.1" if cur < (8, 11, 1) else m.group(2)) + m.group(3)

    return re.sub(r'(id\("com\.android\.application"\) version ")([\d.]+)(")', bump, s)


edit("android/settings.gradle.kts", agp, "Android Gradle Plugin 8.11.1")

print("Patched:", ", ".join(done) if done else "nothing new")
for n in notes:
    print("Note:", n)
sys.exit(0)
