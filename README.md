# Warming up Java
## Mar2026-PRG-JUG-AOT

* **Who:** Karm, karm@ibm.com
* **What:** testing, maintenance: https://github.com/graalvm/mandrel
* **How:** Java, C, Linux (mostly)
* Opinions are my own.

You need at least Java 25 to enjoy this presentation.

![CZJUG](./pics/acFkTvp6.jpg)

--PAGE--
# AOT
There will be a lot of buzzwords:

 - AOT: Ahead-of-Time, build time
 - JIT: Just-in-Time compilation, on the fly
 - Virtual machine: an abstract computer, memory model, execution model,
   in this case we mean JVM
 - bytecode: ops for a made up stack based virtual machine your Java interprets
   or compiles to machine code
 - machine code: ops for your physical CPU
 - Leyden: The name of the project that deals with AOT in the OpenJDK.
 - GraalVM: compiler, JVM, JDK distro, polyglot toolchain
 - native-image: a GraalVM tool that compiles bytecode to machine code
 - assembler: human-readable text representation of machine code
 - Quarkus: Java framework, specialized toolchain, mostly for server side apps
 - WildFly: traditional Java application server

--PAGE--
# Cold start I.

 * Java does cold start, it has to get the bytecode from jars
 * unwrap it, parse it, construct metadata model
 * it does dynamic linkage when it encounters a call, invoke bytecode,
   or data access, i.e. get/put field bytecode
 * such call must be linked, i.e. to replace symbol names with direct memory references
 * all this can trigger further bytecode loading...whole giant classpath

--PAGE--
# Cold start II.

 * When we are finally up and running... static initializers :)
 * Libraries do checking for Java version, compatibility paths...
 * e.g. Netty checking for Unsafe access, Virtual Threads availability
 * Unless you use Quarkus (caveats), runtime annotations parsing
 * Looking up resources that might not be there
 * Service loaders
 * Loading timezones database (yes, really)
 * Bytecode: Interpreter -> C1 -> C2, JIT, tiered compilation,
   feedback-directed optimizations

--PAGE--
# Open World vs. Closed world

 * OpenJDK project Leyden (Open world, traditional, compatible Java)
   * Training phase (canary deployment), cache as much as we can
   * Starts warm(er), benefits from the cache
   * Aims to first reduce the JVM housekeeping
   * second, to cache as much as possible from the app

 * GraalVM (Closed world, constrained Java)
   * Compiles everything to machine code ahead of time
   * We talk Java here, but it's a polyglot system (GraalPy etc.)

Two distinct projects. We as users can benefit from both.

--PAGE--
# Leyden

The primary goal of this project is to improve startup time,
time to peak performance, and footprint of Java programs.

in JDK 25:

* JEP: [JEP 483](https://openjdk.org/jeps/483) Ahead-of-Time Class Loading & Linking
* JEP: [JEP 515](https://openjdk.org/jeps/515) Ahead-of-Time Method Profiling
* JEP: [JEP 514](https://openjdk.org/jeps/514) Ahead-of-Time Command-Line Ergonomics

AOT
.aot (arbitrary name) file is fundamentally an extension of
the CDS archive (.jsa) format.
A memory-mapped file containing various data regions.
(CDS as in  Class-Data Sharing)

--PAGE--
# Leyden flags

AOT caches (from JEP 483) speed up application startup by preloading classes,
avoiding runtime discovery, loading, and linking.
Can be two steps:

Run java in record mode to generate an AOT configuration file.
Run java in create mode to build the AOT cache from the configuration.

    $ java -XX:AOTMode=record -XX:AOTConfiguration=app.aotconf -cp app.jar com.example.App ...
    $ java -XX:AOTMode=create -XX:AOTConfiguration=app.aotconf -XX:AOTCache=app.aot

JEP 514 introduces a new java launcher option, -XX:AOTCacheOutput=<file>,
which combines the record and create modes into one step.

    $ java -XX:AOTCacheOutput=app.aot -cp app.jar com.example.App ...

The JVM handles the training run, creates a temporary AOT configuration file,
generates the AOT cache, and deletes the temporary file.
Production runs remain unchanged:

    $ java -XX:AOTCache=app.aot -cp app.jar com.example.App ...

--PAGE--
# Example 1 - Hello World

What does it take to print to a Linux terminal.
See:

```
example1/Main_ASM
example1/Main_ASM/Main.s
example1/Main_ASM/run.sh
example1/Main_ASM/build.sh

example1/Main_C
example1/Main_C/Main.c
example1/Main_C/run.sh
example1/Main_C/build.sh

example1/Main_Java
example1/Main_Java/Main.java
example1/Main_Java/run.sh
example1/Main_Java/MANIFEST.MF
example1/Main_Java/build.sh

example1/Main_JavaAOT
example1/Main_JavaAOT/Main.java
example1/Main_JavaAOT/run.sh
example1/Main_JavaAOT/MANIFEST.MF
example1/Main_JavaAOT/build.sh

example1/Main_JavaAOTMany
example1/Main_JavaAOTMany/Main.java
example1/Main_JavaAOTMany/run.sh
example1/Main_JavaAOTMany/MANIFEST.MF
example1/Main_JavaAOTMany/build.sh

example1/Main_JavaNative
example1/Main_JavaNative/Main.java
example1/Main_JavaNative/run.sh
example1/Main_JavaNative/MANIFEST.MF
example1/Main_JavaNative/build.sh

example1/Main_JavaAOTAnalyze
example1/Main_JavaAOTAnalyze/Main.java
example1/Main_JavaAOTAnalyze/run.sh
example1/Main_JavaAOTAnalyze/MANIFEST.MF
example1/Main_JavaAOTAnalyze/build.sh
example1/Main_JavaAOTAnalyze/main.aot
```

--PAGE--
# Example 2 - Quarkus

* Open world vs Closed world; Quarkus can be closed-world, mostly build-time inited AOT.
* `example2/webapp` - web app intentionally doesn't use WebSockets, each image is a request/response

### Build and demo

Native build:

```
export JAVA_HOME=/home/karm/X/JDKs/mandrel-java25-25.0.2.0-Final/;export GRAALVM_HOME=${JAVA_HOME};export PATH=${JAVA_HOME}/bin:${PATH}
./mvnw package -Dnative
mv target target_native
```
Takes time; no training run though. (No PGO data used here.)

HotSpot build:
```
./mvnw package
```

### Basic AOT
Poor training run.

    java -XX:AOTCacheOutput=bad.aot -Xlog:aot -jar target/quarkus-app/quarkus-run.jar

### Good AOT
Better training run.

    java -XX:AOTCacheOutput=good.aot -Xlog:aot -jar target/quarkus-app/quarkus-run.jar

Show sunset on http://localhost:8080/ and let it run... No clear way to know how long though unless we use leyden-analyzer.

### Demo perf...

* Time to first HTTP OK request
* RSS

```
./testperf.java
```

Also let's have a look at the rump up:

```
./hyperfoil.sh
```

### AOT files

 * time to do the training
 * the size of the .aot file (easily dozens of MB and more)
 * each file depends on the particular platform and JDK

--PAGE--
# Example 3 - Fiji

* Life sciences bioimagery studio and more
* Inherently open world, plugins, macro language...
* A mix of legacy plugins; users expected to load their own plugins as jars
* Users glue their own plugins together with a macro, DSL, language
* Users are mostly not Java programmers

```
$ cd example3/Fiji
```

Vanilla Fiji **with no code modifications** except for:
* deleted the JDK distributed with it as we use our own
* added a custom launcher `run.sh` so as we control `java` arguments

We want to study a co-localization of staining from fluorescent microscopy imagery.
The .czi file is what ZEISS microscope produces. We use this as an example:

    Colocalization of Cnr1 with Glp1r, Gpr65 or Phox2b and Gpr65 with Advillin in mouse nodose ganglia.
    https://zenodo.org/records/16990201
    Avil_Gpr65_NG5_10x_8x_mean.czi

```
./run.sh
cat ./data.txt
Number of Co-localized Clusters: 191
```

We started the Java application, initialized JVM, loaded 23MB Avil_Gpr65_NG5_10x_8x_mean.czi
image, split its 3 layers, performed some basic image processing
and for the sake of this example terminated the application.

```
$ vim ./run.sh
```

Note:

```
 21 # Create
 22 #AOT="-XX:AOTCacheOutput=app.aot"
 23 # Use
 24 #AOT="-XX:AOTCache=app.aot"
 25 # None
 26 #AOT=
 27 if [ ! -v LOOP ]; then
 28   LOOP=1
 29 fi
```

Let's build AOT cache. Note the macro language at the end of `run.sh`, we will loop the operation for some time. The single run likely creates a suboptimal, not warmed-up cache; perhaps loading images in a loop would help. No clear way to tell if it's enough though.

```
AOT="-XX:AOTCacheOutput=app.aot" LOOP=100 ./run.sh
```

100 iterations training run take several minutes, produces 59MB app.aot. 10 iterations produce 55MB app.aot cache file.

## Performance test

### No AOT, no Leyden used

```
$ hyperfine --warmup 3 'AOT="" LOOP=1 ./run.sh'
```

### With AOT cache

```
$ hyperfine --warmup 3 'AOT="-XX:AOTCache=app.aot" LOOP=1 ./run.sh'
```

As you can see, without any modification of the giant legacy codebase, we made users'
work much faster, easily by almost cca 40%.

--PAGE--
# Example 4 - WildFly

* Our beloved Wildfly, open world, traditional apps...
* In your Wildfly installation:

### No AOT

```
$ ./standalone.sh -b=127.0.0.1 --server-config=standalone-full.xml
```

Note **started in**.

### AOT

Create cache:

```
$ JAVA_OPTS="-XX:AOTCacheOutput=app.aot -Xlog:aot,cds" ./standalone.sh -b=127.0.0.1 --server-config=standalone-full.xml
```

And we have a 103MB app.aot produced. That is the largest example in this demo.

Use the cache:

```
$ JAVA_OPTS="-XX:AOTCache=app.aot" ./standalone.sh -b=127.0.0.1 --server-config=standalone-full.xml
```

Note **started in**.

No modifications to the codebase. Mind the app.aot is platform dependent and Java version dependent.

--PAGE--
# Enterprise Floppy Disk

![Enterprise Floppy disk](./pics/BGenf3SA.jpg)

    /run/media/karm/Floppy/Floppy $COLUMNS $LINES

![Java program native-image from floppy disk](./pics/home_demo_floppy_disk.gif)

* [Video with sound](https://drive.google.com/file/d/1E5y5S4qGoRDTVWmK8SGjGLlR6apHAC1k/view?usp=sharing)

--PAGE--
# Integrate Leyden it in your tests

 * [Quarkus Integration tests](https://quarkus.io/guides/getting-started-testing#generating-an-aot-cache-during-integration-tests)
 * [Quarkus Leyden Part 1](https://quarkus.io/blog/leyden-1/)
 * [Quarkus Leyden Part 2](https://quarkus.io/blog/leyden-2/)

--PAGE--
# Leyden analyzer

EPIC [Java AOT Cache Diagnostics Tool](https://github.com/Delawen/leyden-analyzer)
Credit: María Arias de Reyna Domínguez et al.

1. The High-Level Summary


    info

2. Listing the Specific JITted Methods


    ls -t=CompileTrainingData

3. Exploring a Specific Package or Method


    ls --trained -pn=your.app.package

Grab one method:

    describe -t=Method -i="void java.lang.String.checkIndex(int, int)"

That was from training run.
Now monitor how much is used in production run:

1. Generating the production.log


    java -XX:AOTCache=main.aot -Xlog:class+load=info,aot+codecache=debug:file=production.log:level,tags -jar Main.jar

2. Loading data into the Analyzer

Once you have `aot.map` (from the training run) and `production.log` (from the production run), start up the leyden-analyzer interactive console and load them both:

    load aotCache aot.map
    load productionLog production.log

Optionally:

    load trainingLog training.log

at this point so the analyzer has the full context if you need to dig into the cache.

3. Finding the misses

To see which classes were loaded during your production run but were not found in the AOT cache:

    ls -t=Class --use=notCached

 * spits out a list of elements. If a class is on this list, it means your app explicitly needed it at runtime, but the JVM had to load it from scratch because it wasn't in the cache.

4. Investigating


    describe -i=your.missing.ClassName --use=both -v

It could be missed in the training run...

    warning -i=your.missing.ClassName

--PAGE--
# Links

Project Leyden:
https://openjdk.org/projects/leyden/

Adoptium Temurin JDK 25
https://github.com/adoptium/temurin25-binaries/releases/

Mandrel (GraalVM distribution)
https://github.com/graalvm/mandrel/releases/tag/mandrel-25.0.2.0-Final

Quarkus example apps
https://code.quarkus.io/

Life sciences, bio-imagery, microscopy, not only Python out there!
https://fiji.sc/
https://www.openmicroscopy.org/bio-formats/
https://imagej.net/ij/developer/index.html

Command line app crude speed test:
https://github.com/sharkdp/hyperfine

Serious web app performance toolkit:
https://github.com/Hyperfoil/Hyperfoil

Perf on Linux:
https://www.brendangregg.com/perf.html

Profiling Java:
https://github.com/async-profiler/async-profiler/

WildFly app server:
https://www.wildfly.org/downloads/

Java scripting out of the box anywhere
https://www.jbang.dev/

Leyden analyzer
https://github.com/Delawen/leyden-analyzer

--PAGE--
# Try it today:

* get Java 25 from https://adoptium.net/
* start your favorite Java app:
* `java -XX:AOTCacheOutput=main.aot -Xlog:aot,cds -jar Main.jar`
* work with it, do what you usually do
* stop it
* start it again with a warm cache:
* `java -XX:AOTCache=main.aot -jar Main.jar`

...and try Java native-image today too:
https://github.com/graalvm/mandrel/releases/
