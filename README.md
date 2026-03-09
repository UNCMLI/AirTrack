****  AirTrack GLT XML Track Analyzer (MATLAB)  ****
A MATLAB tool for importing, visualizing, filtering, and quantitatively analyzing bead/particle tracks exported from TrackMate‑style XML files.
This script supports interactive quality control and computes kinematic metrics across baseline, air‑pulse, and recoil phases. Output is saved to Excel for downstream statistical analysis.

✨ Features

Reads TrackMate/compatible XML files (<Tracks>, <particle>, <detection>).
Automatically extracts:

spatial units (micron)
time units (sec)
frame interval (fps)

Falls back to user prompt if XML lacks scale or timing metadata.
Displays per‑bead polar trajectories with start/end markers.
Plots radial displacement vs. frame.
Interactive keep/discard filtering of bead tracks.
Replots only kept tracks, computes ensemble mean ± standard deviation.
Lets user mark four cursor points to define analysis windows:

Baseline start
Air pulse start
Air pulse end
Recovery end

Computes:

MCC velocity & displacement
Air‑pulse velocity, displacement, angle, R²
Recoil velocity, displacement, angle
Net displacement

Automatically exports:

.fig file of the figure
.xlsx with particle‑level metrics + ensemble summary

📂 Repository Structure (recommended)
GLT-XML-Track-Analyzer/
│
├── GLT_XML_TrackAnalyzer.m     # main script
├── unitglt2.m                  # helper function (required)
│
├── example-data/               # (optional) sample XML files
├── figures/                    # (optional) example plots
│
├── README.md
├── LICENSE
└── CITATION.cff


🔧 Requirements

MATLAB R2018b or later
Excel write capability:

Windows: built‑in Excel or xlswrite
macOS/Linux: writetable handles Excel output automatically

Dependency:

unitglt2.m must be on the MATLAB path

🚀 Quick Start

1. Clone the repository
Shellgit clone https://github.com/<your-username>/<your-repo>.gitcd <your-repo>Show more lines

2. Launch MATLAB and add the folder to your path
MATLABaddpath(genpath(pwd));Show more lines

3. Run the script
MATLABGLT_XML_TrackAnalyzerShow more lines

4. Select your XML file
The script will automatically parse tracks and ask you to keep/discard each one.

5. Replot + Mark Analysis Window

When prompted:

Press any key Click four points on the radial-displacement plot

baseline start
pulse start
pulse end
recovery end

6. Results are saved automatically
The script generates:

<filename>.fig — saved figure
<filename>.xlsx — Excel summary with:

Particle metrics (main sheet)
Ensemble radial summary (Rsummary sheet)


📊 Output Excel File Format
Sheet 1 — Particle Summary

ColumnDescriptionParticle_IDTrack index from XMLMCC_Velocity (µm/s)Pre-pulse velocityMCC_Displacement (µm)Pre-pulse displacementAir_Pulse_Velocity (µm/s)Velocity during pulseAir_Pulse_Displacement (µm)Pulse displacementAir_Pulse_Angle (degrees)Direction of motionAir_Pulse_R_SquaredFit qualityRecoil_Velocity (µm/s)Velocity post‑pulseRecoil_Displacement (µm)Recovery displacementRecoil_Angle (degrees)Recovery directionNet_Displacement (µm)Overall displacement
Sheet “Rsummary”
Time (s), Mean_Displacement (µm), STDEV_Displacement (µm)

🖼 Example Figures (optional placeholders)
You can add actual images here later:
figures/
 ├── example_polar_plot.png
 ├── example_radial_plot.png
 └── example_ensemble_mean.png

🧪 Tested Data Sources

TrackMate XML export
Custom MATLAB XML files (with required tag structure)

📝 Citation
If you use this script in your research, please cite:
Shenoy et al. "Cilia-independent gas-liquid transport, a third mechanism mediating airway mucus clearance", JCI 2026

📄 License
Standard MIT License
