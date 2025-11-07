#!/bin/bash
pushd $(dirname "$0")

rm -f Main.class main.aot main.aotconf Main.jar aot.map* training.log*
#export JDK_AOT_VM_OPTIONS="-Xmx64m -Xms64m"

javac Main.java

#Having an app in a module or a jar works with AOT:
jar cfm Main.jar MANIFEST.MF Main.class

# Create an AOT cache with method profiles using a single
# command, simple, small apps, local.
#  -Xlog flags to generate aot.map and training.log for leyden-analyzer
java -XX:AOTCacheOutput=main.aot \
     -Xlog:aot+map=trace,aot+map+oops=trace,aot=warning:file=aot.map:none:filesize=0 \
     -Xlog:aot+resolve*=trace,aot+codecache+exit=debug:file=training.log:level,tags \
     -jar Main.jar
