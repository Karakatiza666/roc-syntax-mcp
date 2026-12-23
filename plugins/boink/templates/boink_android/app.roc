## A native Android app (Jetpack Compose) as a .boink template: the mobile vocabulary, a lazy
## list, HTTP with a spinner, storage and animation.
##
## The elements are `column`, `row`, `list`, `form`, `text`, `button`, `text-field`, `checkbox`,
## `picker`, `image` and `progress`, with typed attributes of `mobile.Mobile`. Html does not apply.
##
## Build it (NDK 27.2.12479018 in ANDROID_NDK_HOME, the SDK in ANDROID_HOME, a JDK 21, Gradle):
##   boink new my-app --platform=android
##   boink build --target=arm64glibc --output=app-arm64.a app.roc
##   boink build --target=x64glibc --output=app-x64.a app.roc
##   sh ~/.cache/roc/packages/<hash>/android/apk.sh apk out arm64-v8a=app-arm64.a x86_64=app-x64.a
## <hash> is the one in the platform URL, and the result is out/app-debug.apk. `boink dev` does
## not run Android apps. `boink check` needs only roc.
##
## | Part | On Android |
## |---|---|
## | `Stored.local`, `<boink:persist>`, `<boink:query>` | a file of the app; `Stored.session` is process memory |
## | `Http` | works, `.credentials(Include)` too; `Http.open!` and `.file_body` are errors |
## | Cleartext HTTP | none in a release APK; a debug APK allows 127.0.0.1 and localhost |
## | A `routes/` tree | works as in topic boink_routes: the system Back goes one entry back, and `<boink:leave>` holds it |
## | Icon and launch screen | resources of the host project: `mipmap/ic_launcher_foreground`, `drawable/splash_icon` |
##
## The iOS target takes the same words, but Boink has no released iOS host.
app [Model, main] {
	core: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-core-HANZqx1L1K1ni4MJ7zGrCUty9kJnqCPEcZqb1Li5JR97.tar.zst",
	mobile: "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-mobile-FUSzowvSBAf3v3z9z2b8QGcZqL77F1gDsLfuRLT2zcY1.tar.zst",
	pf: platform "https://github.com/Karakatiza666/roc-boink/releases/download/0.0.7/roc-boink-android-HMPZvohY7JziSFuBvsa3RW59RxYddNMDuhrZYDmF3fqt.tar.zst",
}

import core.App
import core.View
import core.Ctx
import core.Template
import Inbox

Model : Inbox.Model

main = App.{ init!, view, ops }

init! : Str, Ctx(Model) => Model
init! = |args, ctx| Inbox.init!(args, ctx)

view : View(Model)
view = Inbox.view

ops : (Template.Block -> Ctx(Model)), (Template.Block, View(Model) => {}) -> Template(Model)
ops = Inbox.ops
