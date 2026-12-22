import java.io.FileInputStream
import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")

if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

val flutterSdkPath = Properties().apply {
    rootProject.file("local.properties").inputStream().use(::load)
}.getProperty("flutter.sdk") ?: error("flutter.sdk is missing from local.properties")
val flutterProguardRules = File(
    flutterSdkPath,
    "packages/flutter_tools/gradle/flutter_proguard_rules.pro",
)
check(flutterProguardRules.isFile) {
    "Flutter ProGuard rules not found at ${flutterProguardRules.path}"
}

val disableGeolocatorDiagnostic = providers
    .gradleProperty("disableGeolocatorDiagnostic")
    .map(String::toBoolean)
    .getOrElse(false)

android {
    namespace = "ar.com.suelosar"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "ar.com.suelosar"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        buildConfigField(
            "boolean",
            "DISABLE_GEOLOCATOR_DIAGNOSTIC",
            disableGeolocatorDiagnostic.toString(),
        )

        // Nombre de app por defecto (usado por la variante "prod"). La
        // variante "beta" lo sobreescribe con su propio resValue más abajo.
        // AndroidManifest.xml referencia "@string/app_name" en vez de un
        // literal para que esto funcione.
        resValue("string", "app_name", "SuelosAR")
    }

    // Variante Beta (ar.com.suelosar.beta) para poder instalarla junto a la
    // versión normal (ar.com.suelosar) en el mismo dispositivo, y así probar
    // MapLibreEngine sin afectar la app de Google Play. "prod" no agrega
    // ningún sufijo, por lo que mantiene exactamente el applicationId y el
    // comportamiento actuales.
    flavorDimensions += "env"
    productFlavors {
        create("prod") {
            dimension = "env"
        }
        create("beta") {
            dimension = "env"
            applicationIdSuffix = ".beta"
            versionNameSuffix = "-beta"
            resValue("string", "app_name", "SuelosAR Beta")
        }
        create("hostedQa") {
            dimension = "env"
            applicationIdSuffix = ".hostedqa"
            versionNameSuffix = "-hosted-qa"
            resValue("string", "app_name", "SuelosAR QA hospedada")
        }
        create("hostedQaSync") {
            dimension = "env"
            applicationIdSuffix = ".hostedqasynctest"
            versionNameSuffix = "-hosted-qa-sync"
            resValue("string", "app_name", "SuelosAR QA Sync")
        }
        // Standalone APK distributed outside Google Play. Dart uses the
        // `web` flavor to keep Play Feature Delivery APIs disabled; the APK
        // packages provincial archives as regular assets.
        create("web") {
            dimension = "env"
            // Reuse the existing province module variants when assembling a
            // standalone APK. The modules remain on-demand in prodRelease.
            matchingFallbacks += listOf("prod")
        }
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
            storeFile = keystoreProperties.getProperty("storeFile")?.let { configuredPath ->
                if (configuredPath.replace('\\', '/').startsWith("keys/")) {
                    rootProject.projectDir.parentFile.resolve(configuredPath)
                } else {
                    rootProject.file(configuredPath)
                }
            }
            storePassword = keystoreProperties["storePassword"] as String
        }
    }

    buildFeatures {
        buildConfig = true
        resValues = true
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                flutterProguardRules,
                "proguard-rules.pro",
            )
        }
    }

    // Fase 11B/12A: both Santa Fe's and Buenos Aires' soil-polygon PMTiles
    // are assets-only deferred components (see pubspec.yaml), delivered on
    // demand via Play Feature/Asset Delivery instead of shipping inside the
    // base module.
    dynamicFeatures += setOf(
        ":santaFePmtiles",
        ":buenosAiresPmtiles",
        ":cordobaPmtiles",
        ":sanLuisPmtiles",
    )
}

dependencies {
    implementation("com.google.android.play:feature-delivery:2.1.0")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}
flutter {
    source = "../.."
}

// La variante Beta usa el applicationId "ar.com.suelosar.beta", que no
// figura en google-services.json (solo tiene registrado "ar.com.suelosar"),
// así que las tareas nativas de Google Services/Crashlytics fallarían para
// Beta con "No matching client found for package name". Esto NO afecta a
    // Firebase en tiempo de ejecución: lib/main.dart inicializa Firebase con
    // FirebaseOptions explícitas (firebase_options.dart), no con los recursos
    // que generan estas tareas. Los entrypoints QA no usan Firebase. Deshabilitar
    // estas tareas para Beta y HostedQa evita exigir clientes de Firebase con
    // application IDs de prueba; no toca google-services.json ni producción.
afterEvaluate {
    tasks.matching {
        (it.name.contains("Beta") || it.name.contains("HostedQa")) &&
            (it.name.contains("GoogleServices") || it.name.contains("Crashlytics"))
    }.configureEach {
        enabled = false
    }
}

// Los flavors que muestran el mapa (prod, beta, web) deben declarar MapLibre.
// Sin el dart-define la app usa FlutterMap sin avisar (así salieron los APK del
// 15/12/2026). Release exige "true"; Debug y Profile admiten además "false",
// para probar FlutterMap a propósito.
fun registerMapLibreCheck(taskName: String, allowFalse: Boolean) =
    tasks.register(taskName) {
        val encodedDefines = providers.gradleProperty("dart-defines")
        doLast {
            val value = encodedDefines.orNull.orEmpty()
                .split(",")
                .filter { it.isNotBlank() }
                .map { String(Base64.getDecoder().decode(it), Charsets.UTF_8) }
                .lastOrNull { it.startsWith("SUelosAR_MAPLIBRE_NATIVE=") }
                ?.substringAfter("=")
            if (value != "true" && !(allowFalse && value == "false")) {
                throw GradleException(
                    "Falta --dart-define=SUelosAR_MAPLIBRE_NATIVE=true. Release " +
                        "exige true; Debug y Profile admiten false. Para producir, " +
                        "usar build_android.bat, build_googleplay.bat o " +
                        "scripts/build_android_release.ps1.",
                )
            }
            if (value == "false") {
                logger.warn("AVISO: compilando con FlutterMap (MapLibre desactivado a propósito).")
            }
        }
    }

val checkMapLibreDefine = registerMapLibreCheck("checkMapLibreDefine", allowFalse = true)
val checkMapLibreDefineRelease =
    registerMapLibreCheck("checkMapLibreDefineRelease", allowFalse = false)

tasks.matching {
    it.name.matches(Regex("pre(Prod|Beta|Web)(Debug|Profile)Build"))
}.configureEach {
    dependsOn(checkMapLibreDefine)
}

tasks.matching {
    it.name.matches(Regex("pre(Prod|Beta|Web)ReleaseBuild"))
}.configureEach {
    dependsOn(checkMapLibreDefineRelease)
}
