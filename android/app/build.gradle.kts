import java.util.Properties

plugins {
    id("com.android.application")
}

// Ключ подписи читается из android/keystore.properties (в публичный репозиторий не попадает).
val keystorePropsFile = rootProject.file("keystore.properties")
val keystoreProps = Properties().apply {
    if (keystorePropsFile.exists()) keystorePropsFile.inputStream().use { load(it) }
}
val uploadKey = keystoreProps.getProperty("storeFile")?.let { rootProject.file(it) }
val hasUploadKey = uploadKey != null && uploadKey.exists()

android {
    namespace = "com.pocket_psychologist"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.pocket_psychologist"
        minSdk = 26
        targetSdk = 36
        // Play Console: versionCode должен быть больше последнего загруженного.
        versionCode = 34
        versionName = "1.31"
    }

    signingConfigs {
        if (hasUploadKey) {
            create("release") {
                storeFile = uploadKey
                storePassword = keystoreProps.getProperty("storePassword")
                keyAlias = keystoreProps.getProperty("keyAlias")
                keyPassword = keystoreProps.getProperty("keyPassword")
                storeType = "PKCS12"
                enableV1Signing = true
                enableV2Signing = true
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            isShrinkResources = false
            if (hasUploadKey) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    bundle {
        language {
            // Весь интерфейс — в базовом модуле, чтобы Play не отдавал
            // устройствам без нужного языка пустые строки.
            enableSplit = false
        }
        density {
            enableSplit = true
        }
        abi {
            enableSplit = true
        }
    }
}

// Корень проекта: там лежит само веб-приложение (index.html, *.js, *.css, audio/, portraits/).
val webRoot = rootProject.projectDir.parentFile
val generatedAssetsDir = layout.projectDirectory.dir("src/main/assets")

val copyWebAssets by tasks.registering(Copy::class) {
    description = "Копирует статическое веб-приложение из корня проекта в assets APK/AAB."
    group = "build"
    from(webRoot) {
        include("index.html", "*.js", "*.css")
        include("author_avatar.jpg")
        include("audio/**", "portraits/**", "fonts/**")
    }
    into(generatedAssetsDir)
}

tasks.named("preBuild").configure {
    dependsOn(copyWebAssets)
}

tasks.named("clean").configure {
    doLast {
        project.delete(generatedAssetsDir.asFile)
    }
}
