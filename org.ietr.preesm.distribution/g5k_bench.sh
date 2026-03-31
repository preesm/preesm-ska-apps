#!/bin/bash

set -e
set -x

# =============================
# PARAMÈTRES UTILISATEUR
# =============================


WORK=$HOME
SIF=$WORK/sdp_pipeline.sif
MS=$WORK/SB155.rebin.MS
OUT=$WORK/output

BIN=/usr/local/bin/dft

OUTPUT_FILE="sdp_pipeline_timing_simsmall.csv"

# paramètres à balayer
NUM_NODE_LIST=(2 4 8)
DIST_LIST=(0 1 2)
GRID_DEGRID_LIST=(0)
GRID_SIZE_LIST=(1024 2048 4096)
NUM_MINOR_CYCLE_LIST=(1)
NUM_MAJOR_CYCLE=1
# =============================
# Vérifs environnement OAR
# =============================

if [ -z "$OAR_NODEFILE" ]; then
  echo "❌ Tu dois lancer ce script dans une réservation OAR"
  exit 1
fi

echo "Nodes utilisés :"
cat $OAR_NODEFILE

mkdir -p $OUT

# =============================
# Copie locale du MS sur chaque noeud
# =============================

LOCAL_BASE=/tmp/sdp_ms_$OAR_JOB_ID

echo "📂 Copie locale du MeasurementSet sur chaque noeud"

for node in $(sort -u $OAR_NODEFILE); do
    echo "→ $node"
    oarsh $node "mkdir -p $LOCAL_BASE; cp -r $MS $LOCAL_BASE/"
done

echo "✅ Copie terminée"

# =============================
# Génération listes MPI
# =============================
for NUM_NODE in "${NUM_NODE_LIST[@]}"; do

  NB_SERIES=2
  VIS_SERIES=("100000" "1000000")

  MS_LISTS=()
  NUM_VIS_LISTS=()

  for ((s=0; s<NB_SERIES; s++)); do
      vis_block=$(yes "${VIS_SERIES[$s]}" | head -n $NUM_NODE | paste -sd "," -)
      ms_block=$(yes "$LOCAL_BASE/$(basename $MS)" | head -n $NUM_NODE | paste -sd "," -)

      NUM_VIS_LISTS+=("$vis_block")
      MS_LISTS+=("$ms_block")
  done

  echo "MS_LISTS = ${MS_LISTS[@]}"
  echo "NUM_VIS_LISTS = ${NUM_VIS_LISTS[@]}"

  # =============================
  # Benchmarks
  # =============================

  rm -f $OUTPUT_FILE
  touch $OUTPUT_FILE

  echo "Analyse hostfile"
  cat $OAR_NODEFILE
  echo "unique:"
  sort -u $OAR_NODEFILE


  for DIST in "${DIST_LIST[@]}"; do
    for GRID in "${GRID_DEGRID_LIST[@]}"; do
      for cfg in "${!MS_LISTS[@]}"; do
        MS_LIST="${MS_LISTS[$cfg]}"
        NUM_VIS_LIST="${NUM_VIS_LISTS[$cfg]}"

        for GRID_SIZE in "${GRID_SIZE_LIST[@]}"; do
          for NUM_MINOR_CYCLE in "${NUM_MINOR_CYCLE_LIST[@]}"; do

            echo "CMD:"
            echo $BIN $DIST $GRID "$NUM_VIS_LIST" $GRID_SIZE $NUM_MINOR_CYCLE $NUM_MAJOR_CYCLE $NUM_NODE "$MS_LIST"

            start_time=$(date +%s%N)

            mpirun -np $NUM_NODE \
              --tag-output \
              --hostfile $OAR_NODEFILE \
              --mca btl tcp,self \
              --mca btl_tcp_if_include br0 \
              singularity exec --bind $LOCAL_BASE:$LOCAL_BASE,$OUT:$OUT $SIF \
              $BIN \
              $DIST \
              $GRID \
              "$NUM_VIS_LIST" \
              $GRID_SIZE \
              $NUM_MINOR_CYCLE \
              $NUM_MAJOR_CYCLE \
              $NUM_NODE \
              "$MS_LIST" \
              $OUT

            end_time=$(date +%s%N)
            execution_time=$(echo "scale=3; ($end_time - $start_time) / 1000000" | bc)

            echo "$NUM_NODE;$DIST;$GRID;$NUM_VIS_LIST;$GRID_SIZE;$NUM_MINOR_CYCLE;$execution_time" >> $OUTPUT_FILE
          done
        done
      done
    done
  done
done

echo "✅ Bench terminé"

