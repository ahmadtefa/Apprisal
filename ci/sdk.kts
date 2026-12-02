
subprojects {
    val raiseSdk = { extensions.findByName("android")?.withGroovyBuilder { "compileSdkVersion"(36) } }
    if (state.executed) raiseSdk() else afterEvaluate { raiseSdk() }
}
