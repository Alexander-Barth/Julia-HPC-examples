
## Setup

Setup the example (need to be run only once)

```bash
srun --account=$SLURM_ACCOUNT --job-name=test --partition debug-gpu --gres=gpu:1 --time=0:30:00  --mem=40G  --ntasks=1 --cpus-per-task=16 ./setup.sh
```

The setup script must be run on a node with GPU.

## Submitting the job

Run as:

```bash
sbatch --partition debug-gpu --gres=gpu:2 --account=$SLURM_ACCOUNT job.sh script.jl
```

where you replace `$SLURM_ACCOUNT` by your account name or drop this parameter if this is not necessary for your cluster. Consider to adjusty also partition names and resource parameter.

