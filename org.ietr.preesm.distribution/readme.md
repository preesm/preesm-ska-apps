# Distributed simulation with PREESM

This project contains generic distributed solution for the SKAO SDP pipeline.

A former project namely SimSDP has been design to extend PREESM to allocate resources and simulate algorithm deployment at distributed level however this was based on a software pipeline strategies which is not the strategy employed by on-production implementation and SKAO perspective. But we can still use the SimSDP phylosophie to simulate existing distribution strategies by forcing them from the dataflow model for small dataset (e.g.: NenuFAR) to targetted dataset (e.g.:SKAO estimation).



This project contains 3 dataflow distribution:

- <u>Independent</u>: Each node executes the complete imaging pipeline independently on its assigned frequency sub-band. No intermediate data is exchanged between nodes during the major cycles. De-
  convolution is performed locally using only local Visibilities. 
- <u>Centralized</u>: Each node performs gridding, FFT, and dirty image computation on its assigned frequency sub-band. After each major cycle, the locally computed dirtyimages are gathered on a root node using `MPI_Gather`. The root node performs a global Hogbom CLEAN on the assembled full-resolution image. The updated image model is then redistributed to all nodes using `MPI_Scatter` before the next major cycle begins. 
- <u>Decentralized</u>: Each node computes its local dirty image during the first major cycle and performs a local deconvolution. From the second major cycle onward, reconstructed images from all nodes are exchanged using `MPI_Allgather`. Each node then combines its local reconstruction with images received from other nodes, which act as surrogates for the missing visibility information not available locally. 

Since we evaluate multiple configuration, we employ moldable parameters to facilitates the exploration. Moldable parameters will automatically simulate all the value assign to a parameter (e.g.: NUM_NODES=2;4;8;16;32;64).



> [!NOTE]
>
> This project allow simulating distributed behavior not generating distributed code however we provide a modified distributed code.



## Simultation

- Simulating application deployment consist in running worklows: [right click] `Workflows/LatestCodegenMparamsSelection` > `Preesm` > `Run workflow` > `Scenarios/ top_<distribution>_xNodes.scenario`.

It will performs a series of simulation, the gantt popup illustrate the ultimate simulation, the series of simulations results are saved in a CSV file: `Code/generated/top_independent_xNode_exhaustiveDSE_log.csv`.

The distribution is modeled in `Algo/top_independent.diagram` where the `NUM_NODES` and `NUM_MAJOR_CYCLES` are moldable parameters, a parameter that contains a range of values. The simulator will simulate the distribution deployment for all the parameters values combination.

The multinode SLAM architecture is modeled in `Archi/16CoresX86` where we consider a "core" as a node. Architecture can be automatically generated: [right click] `org.ietr.preesm.distribution` > `preesm` > `Generate Default x86 Architecture` > fill the number of nodes you need. 

The scenarios that allow to connect the PiSDF to the SLAM are stored in \Scenarios folder. Scenarios can be automatically generated: [right click] `org.ietr.preesm.distribution` > `preesm` > `Generate All Possible Scenarios`.

### Case Independent

At the multinode level, the independent distribution simulation consist in running the workflow deploying the sequential PiSDF on a single node since there is no communication between architecture nodes.

### Case Centralized/Decentralized

The simulation is based on a dataflow list scheduling that require a single source actor . Since the pipeline implementation consist in independent `set_Up` actor by architecture node, we add a dummy source `src`, an actor with a timing of 1 (because we can't set lower) in `Scenarios/ top_<distribution>_xNodes.scenario/Timings`.

The other dataflow actors timing consist in running set_up, delta and psi independently at multicore level. We provide the result in `Scenarios/Timings.csv`

The communication timing , corresponding to the MPI communication speeds, is modeled as "Memcopy speeds" in `Scenarios/ top_<distribution>_xNodes.scenario/Timings/Memcopy speeds`. `memcpySetupTime` is considered as the network latency, and `memcpySpeed` is considered as the inverse bandwidth.

## HPC deployment

We provide a modified generated code from PREESM/SimSDP : `code_dft_joint_nnode_ms.zip`. The code has been integrated into a cmake project.

- Running the project: `cmake .` > `make` > `./SEP_Pipeline 0 0 1477782 1024 1 1 /home/orenaud/Desktop/nancep/VirA-SB155/SB155.rebin.MS /home/orenaud/Desktop/output/` where: */SEP_Pipeline</BIN NAME>  <DISTRIBUTION: 0.independent/ 1.centralized/ 2.decentralized>  <GRID_DEGRID: 0.dft/ 1.g2g/ 2.fft> <NUM_VIS1,NUM_VIS2,...>    <MS_PATH1,MS_PATH2,...>* 

We provide a singularity Apptainer receipt: `Singularity2.def`. 

- Building the Singularity image: `sudo singularity build sdp_pipeline.sif Singularity2.def`

- Local singularity test: `singularity exec sdp_pipeline.sif dft 0 0 1477782 1024 1 1 /home/orenaud/Desktop/nancep/VirA-SB155/SB155.rebin.MS /home/orenaud/Desktop/output/`

- Local mpi test:`mpirun -np 1 singularity exec sdp_pipeline.sif dft 0 0 1477782 1024 1 1 /home/orenaud/Desktop/nancep/VirA-SB155/SB155.rebin.MS /home/orenaud/Desktop/output/`.

In case you have the privilege of having access to the Grid5000 experimental testbed:

- Transfer your files: 

  ```bash
  rsync -avh --progress sdp_pipeline.sif orenaud@access.grid5000.fr:rennes
  rsync -avh --progress g5k_bench.sh orenaud@access.grid5000.fr:rennes
  rsync -avh --progress sim_small.ms orenaud@access.grid5000.fr:rennes
  ```

- Connexion to G5K:`ssh orenaud@access.grid5000.fr` > `ssh rennes` 
- MPI test: `oarsub -I -l nodes=2` > `mpirun -np 1 --tag-output --hostfile $OAR_NODEFILE singularity exec --bind ~/output:/output sdp_pipeline.sif dft 0 0 1477782 1024 1 1 /output/sim_small.ms /output/`
- Bench: `chmod +x g5k_bench.sh` > `oarsub -I -l host=8,walltime=03:00:00` > `./g5k_bench.sh`

> [!NOTE]
>
> Note that if you want to deploy on the ruche mesocentre, good luck. You'll need to load modules that are compatible with the version of Singularity you used to generate the image. User permission restrictions and a lack of patience got the better of me. Or you can transfer the code on ruche build an executable and still face permission restrictions...

# References

O.Renaud, S. Wang, N. Gac, "Exploring Algorithmic and Distributed HPC Strategies for Radio Astronomy Using SimSDP", under review Astronomy & computing journal.

O. Renaud, N. Gac, F. Orieux, C. Viou, "[SimSDP, a Rapid Prototyping tool for Radio Astronomy: From NenuFAR Experiments to SKAO-Scale Simulation](https://scholar.google.com/citations?view_op=view_citation&hl=fr&user=cX4uHFkAAAAJ&sortby=pubdate&citation_for_view=cX4uHFkAAAAJ:zYLM7Y9cAGgC)", SiPS IEEE workshop (2025).

A. Honorat, T. Bourgoin, H. Miomandre, K. Desnos, D. Menard, J.-F. Nezan, "[Influence of Dataflow Graph Moldable Parameters on Optimization Criteria](https://hal.science/hal-03752645/file/dasip22.pdf)"

## Authors

- @Ophelie-Renaud (ENS Rennes)
