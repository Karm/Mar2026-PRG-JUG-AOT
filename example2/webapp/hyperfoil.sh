#!/bin/bash

JDK25_HOME="/home/karm/X/JDKs/leyden-latest-release/"
JVM_OPTS=""

# Meteor Lake Ultra 7 165H
# HotSpot Core 1 (CPUs 1,2), Core 2 (CPUs 3,4)
CPU_SET_HOTSPOT="1,2,3,4"

# Native gets Core 3 (CPUs 6,7), Core 4 (CPUs 8,9)
CPU_SET_NATIVE="6,7,8,9"

# Hyperfoil gets 8 E-Cores (CPUs 12-19)
CPU_SET_HYPERFOIL="12-19"

HF_HOST="127.0.0.1"
HF_API="http://${HF_HOST}:8090"
DURATION="120s"
CONNECTIONS=2000
ENDPOINT="/hello"
LABEL="AOT_vs_Native_Warmup"

REPORT_DIR="$(pwd)/reports_$(date +%Y%m%d_%H%M%S)"
mkdir -p "$REPORT_DIR"

turbo() {
    echo "Set perf, disable Turbo Boost"
    sudo cpupower frequency-set -g performance > /dev/null 2>&1
    if [ -f /sys/devices/system/cpu/intel_pstate/no_turbo ]; then
        echo 1 | sudo tee /sys/devices/system/cpu/intel_pstate/no_turbo > /dev/null
    fi
}

cleanup() {
    echo "reset Turbo Boost"
    sudo cpupower frequency-set -g powersave > /dev/null 2>&1
    if [ -f /sys/devices/system/cpu/intel_pstate/no_turbo ]; then
        echo 0 | sudo tee /sys/devices/system/cpu/intel_pstate/no_turbo > /dev/null
    fi
    echo "Killing Quarkus processes"
    pkill -9 -f "webapp-1.0.0-SNAPSHOT-runner" || true
    pkill -9 -f "quarkus-run.jar" || true
    echo "Stopping Hyperfoil Server"
    sudo podman stop hyperfoil-server > /dev/null 2>&1
    sudo podman rm -f hyperfoil-server > /dev/null 2>&1
}
trap cleanup EXIT

start_hyperfoil_server() {
    echo "Starting Hyperfoil on E-Cores ($CPU_SET_HYPERFOIL)..."
    sudo podman run -d --rm \
        --cpuset-cpus="$CPU_SET_HYPERFOIL" \
        --network host \
        --name hyperfoil-server \
        -e JAVA_OPTS="-Djava.net.preferIPv4Stack=true -Dio.hyperfoil.controller.host=0.0.0.0" \
        quay.io/hyperfoil/hyperfoil:latest \
        standalone > /dev/null
    echo "Waiting for API..."
    for i in {1..15}; do
        if curl -s "$HF_API/info" > /dev/null; then
            echo "[OK] Hyperfoil Server is UP!"
            return 0
        fi
        sleep 1
    done
    echo "Hyperfoil Server failed to start."
    exit 1
}

wait_for_endpoints() {
    echo "Waiting for HotSpot (8080) and Native (8081)..."
    for i in {1..20}; do
        if curl -s http://127.0.0.1:8080${ENDPOINT} > /dev/null && \
           curl -s http://127.0.0.1:8081${ENDPOINT} > /dev/null; then
            echo "[OK] Both endpoints are UP!"
            return 0
        fi
        sleep 0.5
    done
    echo "[ERROR] One or both Quarkus instances failed to start."
    exit 1
}

run_concurrent_benchmark() {
    turbo
    start_hyperfoil_server
    echo -e "\n\n"
    echo " Local benchmark: $LABEL"
    echo " Do Not Try This At Work. (You can at home)"
    echo -e "\n\n"

    # 1. Launch HotSpot + AOTCache
    echo "[START] Launching HotSpot (Leyden AOT) on P-Cores ($CPU_SET_HOTSPOT) -> Port 8080"
    env JAVA_HOME="$JDK25_HOME" PATH="$JDK25_HOME/bin:$PATH" \
        taskset -c $CPU_SET_HOTSPOT \
        java -XX:AOTCache=good.aot $JVM_OPTS -jar ./target/quarkus-app/quarkus-run.jar \
        -Dquarkus.http.port=8080 \
        > "$REPORT_DIR/hotspot_aot.log" 2>&1 &
    HOTSPOT_PID=$!

    # 2. Launch Native Image
    echo "[START] Launching Native Image on P-Cores ($CPU_SET_NATIVE) -> Port 8081"
    taskset -c $CPU_SET_NATIVE \
        ./target_native/webapp-1.0.0-SNAPSHOT-runner \
        -Dquarkus.http.port=8081 \
        > "$REPORT_DIR/native.log" 2>&1 &
    NATIVE_PID=$!

    wait_for_endpoints

    YAML_FILE="$REPORT_DIR/${LABEL}.hf.yaml"
    cat <<EOF > "$YAML_FILE"
name: ${LABEL}
http:
  - host: http://localhost:8080
    sharedConnections: ${CONNECTIONS}
  - host: http://localhost:8081
    sharedConnections: ${CONNECTIONS}
phases:
- warmupObservation:
    constantRate:
      duration: ${DURATION}
      usersPerSec: 10000
      maxSessions: 4000
      scenario:
      - test-hotspot-aot:
        - httpRequest:
            authority: localhost:8080
            GET: ${ENDPOINT}
            metric: HotSpot-AOT
            sync: true
      - test-native:
        - httpRequest:
            authority: localhost:8081
            GET: ${ENDPOINT}
            metric: Native-Image
            sync: true
EOF

    echo "Uploading Benchmark YAML"
    curl -s -X POST -H "Content-Type: text/vnd.yaml" --data-binary "@$YAML_FILE" "$HF_API/benchmark"
    echo "Starting Run..."
    RUN_RESPONSE=$(curl -s "$HF_API/benchmark/${LABEL}/start")
    RUN_ID=$(echo "$RUN_RESPONSE" | sed -n 's/.*"id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
    echo "   >> Run ID: $RUN_ID"
    while true; do
        STATUS_JSON=$(curl -s "$HF_API/run/${RUN_ID}")
        if echo "$STATUS_JSON" | grep -q '"completed"[[:space:]]*:[[:space:]]*true'; then
            echo -e "\n[OK] Run Completed."
            break
        elif echo "$STATUS_JSON" | grep -q '"cancelled"[[:space:]]*:[[:space:]]*true'; then
            echo -e "\n[ERROR] Run Cancelled."
            exit 1
        fi
        sleep 3
    done
    echo "Downloading HTML Report..."
    REPORT_FILE="$REPORT_DIR/report_${LABEL}.html"
    curl -s -f "$HF_API/run/${RUN_ID}/report" > "$REPORT_FILE"
    echo "[DONE] Benchmark Complete. HTML: $REPORT_FILE"
}

run_concurrent_benchmark

echo ""
echo "Starting Python HTTP Server..."
cd "$REPORT_DIR" || exit
python3 -m http.server 8000
