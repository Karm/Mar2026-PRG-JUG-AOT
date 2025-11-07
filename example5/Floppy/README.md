Floppy, streamlined:

mvn clean package && native-image -Duser.country=US -Duser.language=en -H:IncludeLocales=en --gc=epsilon -march=native --no-fallback -H:IncludeLocales=en -H:+LocalizationOptimizedMode -jar target/Floppy.jar -Os --add-exports=org.graalvm.nativeimage.base/com.oracle.svm.common.option=ALL-UNNAMED

upx --ultra-brute ./Floppy




