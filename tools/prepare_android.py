"""Apply Android settings to a fresh Flutter-generated native scaffold."""
import pathlib,re
root=pathlib.Path(__file__).resolve().parents[1]
p=root/'android/app/build.gradle.kts';s=p.read_text()
for k,v in [('compileSdk','36'),('targetSdk','36'),('minSdk','24')]:
    s,n=re.subn(rf'\b{k}\s*=\s*[^\n]+',f'{k} = {v}',s,count=1);assert n,k
sign='''signingConfigs {
        create("release") {
            val path = System.getenv("ANDROID_KEYSTORE_PATH")
            if (!path.isNullOrBlank()) {
                storeFile = file(path)
                storeType = "PKCS12"
                storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("ANDROID_KEY_ALIAS")
                keyPassword = System.getenv("ANDROID_KEY_PASSWORD")
            }
        }
    }
    '''
assert 'buildTypes {' in s;s=s.replace('buildTypes {',sign+'buildTypes {',1)
s,n=re.subn(r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)', 'signingConfig = signingConfigs.getByName("release")',s);assert n
p.write_text(s)
p=root/'android/app/src/main/AndroidManifest.xml';s=p.read_text();s=re.sub(r'android:label="[^"]+"','android:label="Uai Bíblia"',s,count=1)
s=s.replace('<application','<uses-permission android:name="android.permission.INTERNET" />\n    <application',1)
# TTS queries may already exist for PROCESS_TEXT; merge instead of duplicating.
query='<intent><action android:name="android.intent.action.TTS_SERVICE" /></intent>'
if '<queries>' in s:s=s.replace('<queries>','<queries>\n        '+query,1)
else:s=s.replace('</manifest>','<queries>'+query+'</queries></manifest>')
p.write_text(s)
import shutil
for density in ['mdpi','hdpi','xhdpi','xxhdpi','xxxhdpi']:
    folder=root/f'android/app/src/main/res/mipmap-{density}';folder.mkdir(parents=True,exist_ok=True)
    shutil.copyfile(root/f'assets/launcher/{density}.png',folder/'ic_launcher.png')
# Bridge: local Android Keystore, audio playback, package verification and installer.
shutil.copyfile(root/'native/MainActivity.kt',root/'android/app/src/main/kotlin/br/com/uai/uai_biblia/MainActivity.kt')
p=root/'android/app/src/main/AndroidManifest.xml';s=p.read_text()
s=s.replace('<application','<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" />\n    <application android:allowBackup="false"',1)
s=s.replace('</application>','''<provider android:name="androidx.core.content.FileProvider" android:authorities="${applicationId}.updates" android:exported="false" android:grantUriPermissions="true">
            <meta-data android:name="android.support.FILE_PROVIDER_PATHS" android:resource="@xml/update_paths" />
        </provider>
    </application>''',1)
p.write_text(s)
p=root/'android/app/src/main/res/xml/update_paths.xml';p.parent.mkdir(parents=True,exist_ok=True);p.write_text('<paths xmlns:android="http://schemas.android.com/apk/res/android"><files-path name="updates" path="updates/" /><cache-path name="audio" path="audio/" /></paths>')
p=root/'android/app/build.gradle.kts';s=p.read_text();s+='\n dependencies { implementation("androidx.core:core:1.15.0") }\n';p.write_text(s)
