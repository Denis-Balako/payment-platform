import org.springframework.boot.gradle.plugin.SpringBootPlugin

plugins {
    id("java-common-conventions")
    id("org.springframework.boot")
}

dependencies {
    implementation("org.springframework.boot:spring-boot-starter")
    developmentOnly(platform(SpringBootPlugin.BOM_COORDINATES))
    developmentOnly("org.springframework.boot:spring-boot-devtools")
}
