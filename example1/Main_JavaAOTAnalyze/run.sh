#!/bin/bash
pushd $(dirname "$0")
# perf stat java -XX:AOTCache=main.aot -jar Main.jar

java -XX:AOTCache=main.aot -Xlog:class+load=info,aot+codecache=debug:file=production.log:level,tags -jar Main.jar

# hyperfine --warmup 5 'java -XX:AOTCache=main.aot -jar Main.jar'

