%% AirTrack_XML_TrackAnalyzer
% Analyze bead/particle tracks from TrackMate-like XML to compute radial displacement
% and kinematic metrics across user-defined phases (baseline, air pulse, recoil).
% The script interactively:
%   1) Prompts you to select an *.xml file containing particle tracks
%   2) Parses <Tracks>/<particle>/<detection> nodes (t, x, y)
%   3) Shows per-bead polar trajectories and radial displacement vs frame
%   4) Lets you keep/discard tracks bead-by-bead
%   5) Replots only the kept tracks and computes ensemble mean ± std
%   6) Lets you mark 4 frame cursors [baseline start, pulse start, pulse end, recovery end]
%   7) Computes velocities, displacements, and angles for MCC, Air Pulse, and Recoil
%   8) Saves results to Excel: per-bead summary + ensemble (Rsummary sheet)
%
% HIGHLIGHTS
% ----------
% * Auto-reads spatial/time units from XML when available (micron/sec)
% * Falls back to user prompts for pixel→micron scale and fps
% * Interactive quality control of tracks before analysis
% * Ensemble radial displacement mean ± std with error bars
%
% INPUT
% -----
% * XML file (TrackMate/compatible): contains <Tracks> with <particle> and <detection t x y>
%   - Required attributes:
%       <Tracks nTracks="..." spaceUnits="micron|..." frameInterval="..." timeUnits="sec|...">
%       <particle nSpots="..."> <detection t="..." x="..." y="..."/> ... </particle>
%
% OUTPUT
% ------
% * Figure 1: (1) Polar bead trajectories (start=green, end=red)
%              (2) Radial displacement vs frame (per kept bead)
%              (3) Ensemble mean ± std (vs time)
% * Figure file: <xml_filename>.fig
% * Excel file:  <xml_filename>.xlsx
%     - Sheet 1 (default): table with columns
%         {'Particle_ID','MCC_Velocity (µm/s)','MCC_Displacement (µm)', ...
%          'Air_Pulse_Velocity (µm/s)','Air_Pulse_Displacement (µm)', 'Air_Pulse_Angle (degrees)', ...
%          'Air_Pulse_R_Squared','Recoil_Velocity (µm/s)','Recoil_Displacement (µm)', ...
%          'Recoil_Angle (degrees)','Net_Displacement (µm)'}
%     - Sheet "Rsummary": {'Time (s)','Mean_Displacement(µm)','STDEV_Displacement (µm)'}
%
% WORKFLOW
% --------
% 1) Run the script ➜ select the XML file.
% 2) Inspect each bead: keep or discard.
% 3) After “Replot Selected Particles,” press any key when prompted.
% 4) Click 4 points on the radial plot (in frames): [baseline start, pulse start, pulse end, recovery end].
% 5) Results are computed and saved to Excel in the same folder as the XML.
%
% REQUIREMENTS
% ------------
% * MATLAB R2018b or later (tested with modern releases)
% * Image Processing Toolbox (recommended for figure handling; not strictly required)
% * Excel I/O capability (on macOS/Linux, `writetable` works; `xlswrite` may require Excel on Windows)
%
% DEPENDENCIES
% ------------
% * unitglt2.m  — helper that fits a unit (linear) motion over selected indices
%                 and returns [velocity, Rsq, distance, angle], with angle in radians.
%   (Place it on the MATLAB path or in the same folder.)
%
% CONFIGURATION NOTES
% -------------------
% * Video_height is defined (1024) for potential Y-inversion; currently unused.
% * Default scale and fps are prompted if XML lacks micron/sec units:
%     defaultScaleMicrons = 1.62601626  (µm/pix)
%     defaultfps          = 500         (frames/sec)
% * `pd = 0.2` sec filters out tracks that start too late (keeps tracks with >= pd*fps samples).
%
% KNOWN LIMITATIONS
% -----------------
% * Uses `polar` (legacy) for quick plots; consider migrating to `polarplot` + angle/r conversions.
% * `xlswrite` is legacy; `writetable` is used for Rsummary. You can modernize all writes with `writetable`.
% * Cursoring uses `ginput(4)` on the active figure—ensure the radial plot is visible and active.
%
% USAGE
% -----
% >> GLT_XML_TrackAnalyzer   % run, select XML, proceed through prompts
%
% CITATION
% --------
% If this code contributes to your work, please cite:
%   Button, B. et al., "Cilia-independent gas-liquid transport, a third mechanism mediating airway mucus clearance", JCI 2026
% LICENSE
% -------
% MIT License
% AUTHORS
% -------
% * Brian Button, Mark Gutay, and Sidd Shenoy (University of North Carolina at Chapel Hill)
% * Contributors welcome via pull requests
%
% VERSION
% -------
% v4.4  (2025-08-15)
%
% -------------------------------------------------------------------------
%%

%% Select XML file
[filename, pathname] = uigetfile('*.xml', 'Select XML file');
if filename == 0
    disp('No file selected.');
    return;
end

%% Import tracks
Video_height = 1024;                                                        % Andor & Fastcam Y height (for inverting videos)
pd = 0.2;                                                                   % Time for start of track in seconds (filter for complete video)
scaleMicrons = 1;                                                                   % Conversion factor µm/pix
try 
    xmlFile = fullfile(pathname, filename);
    docNode = xmlread(xmlFile);

    % Extract relevant information from XML header
    tracksNode = docNode.getElementsByTagName('Tracks').item(0);
    nTracks = str2double(tracksNode.getAttribute('nTracks'));

    spaceUnits = char(tracksNode.getAttribute('spaceUnits'));
    frameInterval = str2double(tracksNode.getAttribute('frameInterval'));
    timeUnits = char(tracksNode.getAttribute('timeUnits'));

    % Check if scale units are in microns and time units are in seconds
    if strcmp(spaceUnits, 'micron') && strcmp(timeUnits, 'sec')
        % Pass scale and time information into variables
        scaleMicrons = 1; % Default value
        fps = 1 / frameInterval; % Calculate frame rate from frame interval
    else
         % Default values for pixel to micron conversion factor and frame rate
        defaultScaleMicrons = '1.62601626';
        defaultfps = '500';
    
        % Prompt the user for pixel to micron conversion and/or frame rate
        prompt = {'Enter pixel to micron conversion factor:', 'Enter frame rate (frames per second):'};
        dlgtitle = 'Input Required';
        dims = [1 50];
        defaultInput = {defaultScaleMicrons, defaultfps};
        userInput = inputdlg(prompt, dlgtitle, dims, defaultInput);
    
         % Convert user input to appropriate data types
        scaleMicrons = str2double(userInput{1});
        fps = str2double(userInput{2});
    end
    % Find all <particle> elements
    particleNodes = docNode.getElementsByTagName('particle');

    numParticles = particleNodes.getLength();

    % Initialize arrays to store data
    allTracks = cell(numParticles, 1);

  
    for i = 0:numParticles-1
        % Get the current <particle> node
        particleNode = particleNodes.item(i);

        % Get the attribute value for nSpots
        nSpots = str2double(particleNode.getAttribute('nSpots'));

        % Initialize arrays to store data for the current particle
        x = zeros(nSpots, 1);
        y = zeros(nSpots, 1);
        t = zeros(nSpots, 1);

        % Get all <detection> elements under the current <particle> node
        detectionNodes = particleNode.getElementsByTagName('detection');
        numDetections = detectionNodes.getLength();

        for j = 0:numDetections-1
            % Get the current <detection> node
            
            detectionNode = detectionNodes.item(j);
            % Extract attribute values for t, x, y
            t(j+1) = str2double(detectionNode.getAttribute('t'));
            x(j+1) = str2double(detectionNode.getAttribute('x'));
            y(j+1) = str2double(detectionNode.getAttribute('y'));
        end 

        % Store data for the current particle
        allTracks{i+1} = struct('t', t, 'x', x, 'y', y);
    end

    % Additional processing with the track data                                  
    c = jet(numParticles);  % color scheme for plots
    Rd = nan(numParticles,1);
    

    screenSize = get(0,'ScreenSize');

    % Define the base figure size
    baseFigWidth = 800; % Base figure width
    baseFigHeight = 600; % Base figure height

    % Calculate the scaling factor based on the screen size
    scalingFactor = min(screenSize(3) / baseFigWidth, screenSize(4) / baseFigHeight);

    % Calculate the scaled figure size while maintaining the aspect ratio
    scaledFigWidth = baseFigWidth * scalingFactor;
    scaledFigHeight = baseFigHeight * scalingFactor;

    % Set the scaled figure size
    figSize = [100, 100, scaledFigWidth, scaledFigHeight];

    % Initialize arrays to store kept X, Y, and Frame
    kept_data = struct();
    valbds = 1; 
    for bd = 1:numParticles
        %yourString = sprintf('Part 2: Processing %d of %d', bd, numParticles);
        %set(handles.handleToTextControl, 'String', yourString); 

        Fr = allTracks{bd}.t;
        T = allTracks{bd}.t/fps;
        X = allTracks{bd}.x*scaleMicrons;
        Y = allTracks{bd}.y*scaleMicrons;
        % Y = Video_height - Y; Use for reverse top to bottom

        [th0,r0] = cart2pol(X,Y);
        [th,r] = cart2pol(X-X(1),Y-Y(1));   % Data is subtracted from initial position

        if ge(numel(Fr), pd*fps)                                                 % If the initial frame is less than before pulse starts, then keep the bead tracks
           % Rd(valbds) = bd;           
           %R(valbds) = r(end)*exp(1i*th(end));
            stemp = sprintf('%d',bd);
            g = figure(1);
            set(gcf, 'Position', figSize);
            movegui(g, 'west');  % Move the figure to the left of the screen
            %figure representing tracked video: 
            subplot(1,3,1);
            title(filename);
            hold on; 
            h = polar(th0,r0);
            h1 = polar(th0(1),r0(1),'gp'); % green star at first position
            set(h1,'MarkerFaceColor','green');
            h2 = polar(th0(end),r0(end),'ro');  %red circle at last positon
            set(h2,'MarkerFaceColor','red');
            set(h,'DisplayName',stemp,'color',c(bd,:));
            xlabel('microns');
            ylabel('microns'); 
            xOffset = 10;
            yOffset = 10;
            text(X(1) + xOffset, Y(1) + yOffset, stemp, 'FontSize', 14, 'Color', c(bd,:));
            text(X(end) + xOffset, Y(end) + yOffset, stemp, 'FontSize', 14, 'Color', c(bd,:));
            hold off; 
            
            hold on;                     
            % figure to show radial displacement vs frame #
            subplot(1,3,2);
            title(['Radial Displacement vs. Frame#']); 
            hold on; 
            plot(Fr,r,'DisplayName',stemp,'color',c(bd,:));
            text(Fr(1), r(1), stemp, 'Color', 'green', 'FontSize', 14); % Add bead number next to initial position
            text(Fr(end), r(end), stemp, 'Color', 'red', 'FontSize', 14); % Add bead number next to last position
            xlabel('Frame #'); 
            ylabel('microns'); 
            hold off;

        % Ask user to keep or discard the track
        choice = questdlg('Do you want to keep this track?', ...
            'Keep Track', ...
            'Yes','No','Yes');
        set(g, 'Visible', 'on');   % Show the figure again
             % Handle response
             switch choice
                case 'Yes'
                     kept_data.(sprintf('Bead%d', bd)).X = X;
                     kept_data.(sprintf('Bead%d', bd)).Y = Y;
                     kept_data.(sprintf('Bead%d', bd)).Frame = Fr;
                     kept_data.(sprintf('Bead%d', bd)).Time = T;
                     clf(g);
                case 'No'
                     % Discard track
                     clf(g);
                     continue;
             end
        end
    end
    close all force
%% Replot Selected Particles

    plot_spacing = 20;                                                     % error bars every x frames on ensemble average plot
    valbds = 1;                                                            % valid bead index based from cutoff
    c = jet(numel(fieldnames(kept_data)));                                  % color scheme for plots
    Rd = nan(numel(fieldnames(kept_data)),1);
    kept_bead_numbers = cellfun(@(x) str2double(regexp(x, '\d+', 'match')), fieldnames(kept_data));
    for idx = 1:numel(kept_bead_numbers)
        bd = kept_bead_numbers(idx);
        bead = sprintf('Bead%d', bd);
        Fr = kept_data.(bead).Frame;
        T = kept_data.(bead).Time;
        X = kept_data.(bead).X;
        Y = kept_data.(bead).Y;
        
        [th0,r0] = cart2pol(X,Y);
        [th,r] = cart2pol(X-X(1),Y-Y(1));   % Data is subtracted from initial position
        if ge(numel(Fr), pd*fps)                                                 % If the initial frame is less than before pulse starts, then keep the bead tracks
            Rd(valbds) = idx;           
        	R(valbds) = r(end)*exp(1i*th(end));
            stemp = sprintf('%d',bd);
            g = figure(1);
            %figure representing tracked video: 
            subplot(1,3,1);
            title(filename);
            hold on; 
            h = polar(th0,r0);
            h1 = polar(th0(1),r0(1),'gp'); % green star at first position
            set(h1,'MarkerFaceColor','green');
            h2 = polar(th0(end),r0(end),'ro');  %red circle at last positon
            set(h2,'MarkerFaceColor','red');
            set(h,'DisplayName',stemp,'color',c(idx,:));
            xlabel('microns');
            ylabel('microns'); 
            xOffset = 10;
            yOffset = 10;
            text(X(1) + xOffset, Y(1) + yOffset, stemp, 'FontSize', 14, 'Color', c(idx,:));
            text(X(end) + xOffset, Y(end) + yOffset, stemp, 'FontSize', 14, 'Color', c(idx,:));
      
            hold off; 
            
            hold on; 

            
            % figure to show radial displacement vs frame #
            subplot(1,3,2);
            title(['Radial Displacement vs. Frame#']); 
            hold on; 
            plot(Fr,r,'DisplayName',stemp,'color',c(idx,:));
            text(Fr(1), r(1), stemp, 'Color', 'green', 'FontSize', 14); % Add bead number next to initial position
            text(Fr(end), r(end), stemp, 'Color', 'red', 'FontSize', 14); % Add bead number next to last position
            xlabel('Frame #'); 
            ylabel('microns'); 
            hold off;

            % copy of radial figure 
            h = figure(2);
            title(['Radial Displacement vs. Frame#']); 
            hold on; 
            plot(Fr,r,'DisplayName',stemp,'color',c(idx,:));
            hold off;

            valbds = valbds+1;
%       else
%            continue;
        end                            
    end
    if (valbds >1)
        ax=findall(h,'Type','line');
        xdata=get(ax,'Xdata');
        ydata=get(ax,'YData');   
        xdata2 = unique(cell2mat(xdata'));
        Frames = xdata2/fps;
        Entracks = nan(length(Frames),length(ydata));
        for i = 1:length(ydata)
            tmp = ydata{i};
            for j = 1:length(tmp)
            	Entracks(j,i) = tmp(j);
            end
       end
       meanR = zeros(size(Entracks,1),1);
       stdR = zeros(size(Entracks,1),1); 
       for f = 1:size(Entracks,1)
            meanR(f) = mean(Entracks(f,~isnan(Entracks(f,:))));
            stdR(f) = std(Entracks(f,~isnan(Entracks(f,:))));
       end
       T2 = Frames; 
       GLT_CC.Rsummary = [T2' meanR stdR];
       %plot Ensemble average and standard deviation in figure 1
       figure(1);
       subplot(1,3,3);
       errorbar(Frames(1:plot_spacing:end), meanR(1:plot_spacing:end), stdR(1:plot_spacing:end),'b','LineWidth',0.1);
       title('Radial Displacement Ensemble Mean and std deviation'); 
       xlabel('Sec'); 
       ylabel('Displacement (micron)'); 
       xlim([0 Frames(end)]);
       set(g,'Name',cd);
       sfig = strcat(filename,'.fig');
       savefig(g,sfig);
       close(2);  %closes temporary figure

    end
       %% Get the window from figure 
       pause;                                                               % Wait for keypress
       tmp = ginput(4);                                                     %start Get Marking inputs
       W = round(tmp);
       W(:,2) = [];
       disp('Cursor Positions (frames)')
       disp(W)
       close(1);

       % Using the window, Analyze the data and output to prism file
       iv = 1;
       Rd = Rd(~isnan(Rd));
       data_temp = nan(length(Rd),11);
       for idx = 1:numel(kept_bead_numbers)
           bd = Rd(idx);
           fprintf('Part 2: Processing Particle %d of %d \n',bd,numel(kept_bead_numbers)); 
           act_bd = kept_bead_numbers(idx);
           bead = sprintf('Bead%d', act_bd);
           Fr = kept_data.(bead).Frame;
           T = kept_data.(bead).Time;
           X = kept_data.(bead).X;
           Y = kept_data.(bead).Y;

           [th0,r0] = cart2pol(X,Y);
           [th,r] = cart2pol(X-X(1),Y-Y(1)); 
           
           try
                try                                                          %Get MCC velocity and distance:
                    i_u0 = 1:(W(1)-1);                  % select frame 1 to cursor #1
                    [v0,~,d0,~] = unitglt2(X,Y,T,i_u0);
                catch err
                    disp('Error in MCC calculation')
                    disp(err.message)
                    v0 = 0;
                    d0 = 0;
                end
                %Find maximal displacement
                i_P = W(2):W(3);                                             % maximum strain
                try
                    [~,mR] = max(r(i_P));
                    mR = W(2)+mR;
                    i_uA = W(1):mR;                                          % index for Air Pulse range from cursor positions
                catch err
                    disp('error in calculating Air Pulse range from cursor positions');
                    disp(err.message)
                    [~,mR] = max(r);
                    i_uA = W(1):mR;
                end
                try
                    [vA,RA,dA,uA] = unitglt2(X,Y,T,i_uA);                   % Caculate air pulse velocity (uA), distance (dA), angle (uA), and fit Rsq (RA)
                catch err
                    disp('error in calculating Air Pulse range from cursor positions');
                    errorMessage = sprintf('Error in function %s() at line %d.\n\nError Message:\n%s', err.stack(1).name, err.stack(1).line, err.message);                  
                    fprintf(1, '%s\n', errorMessage);                      
                    % Nothing to do here, will leave everything as NaNs.
                end

                i_uR = mR:W(3);                                            % Calculate recoil period (usingnet_displ end of pusle (mR) to 3rd point (why not 4th)???
                try
                    [vR,~,dR,uR] = unitglt2(X,Y,T,i_uR);                   % Caculate recoil velocity (uR), distance (dR), angle (uR), and fit is ignored! dR is only part of recovery (fastest)?
                    max_index = min(W(4), length(r)-1);
                    dRC = abs(r(mR) - r(max_index));                            % drc is distance from end of pulse to end of recovery. The one to use.
                catch err
                    disp('error in calculating Recoil period')
                    errorMessage = sprintf('Error in function %s() at line %d.\n\nError Message:\n%s', err.stack(1).name, err.stack(1).line, err.message);                  
                    fprintf(1, '%s\n', errorMessage);  
                    dRC = abs(r(mR) - r(end));
                    vR = 0;
                    dR = 0;
                    uR = 0;
                end
                vAir = vA - v0;                                            % Net pulse velocity (Pulse - MCC)
                max_index = min(W(4), length(r)-1);
                net_displ = abs(r(max_index)*exp(1i*th(max_index))- r(W(1))*exp(1i*th(W(1)))); %Something else
                data_temp(iv,:) = abs([bd, abs(v0),abs(d0), abs(vAir),abs(dA),rad2deg(angle(uA)),RA,abs(vR),abs(dRC),rad2deg(angle(uR)),net_displ]);  % change line 188 (data_temp def) if changing #
                GLT_CC.window = W;
                GLT_CC.fname = filename;
                GLT_CC.ids(iv) = bd;
                iv = iv +1;
           catch err
                disp('Error in Processing Bead')
                errorMessage = sprintf('Error in function %s() at line %d.\n\nError Message:\n%s', err.stack(1).name, err.stack(1).line, err.message);                  
                fprintf(1, '%s\n', errorMessage);  
                continue;
           end
       end
       % sort rows based on CC R^2, overall displacement and CC -initial
       GLT_CC.prsm = sortrows(data_temp,[7 11],"descend");
       headerNames = {'Particle_ID', 'MCC_Velocity (µm/s)', 'MCC_Displacement (µm)', ...
               'Air_Pulse_Velocity (µm/s)', 'Air_Pulse_Displacement (µm)', 'Air_Pulse_Angle (degrees)', ...
               'Air_Pulse_R_Squared', 'Recoil_Velocity (µm/s)', 'Recoil_Displacement (µm)', ...
               'Recoil_Angle (degrees)', 'Net_Displacement (µm)'};
      headerRow = cell(1, numel(headerNames));
      for i = 1:numel(headerNames)
         headerRow{i} = headerNames{i};
      end
      
      GLT_CC.prsm_cell = num2cell(GLT_CC.prsm);                             % Convert GLT_CC.prism to a cell array 
      GLT_CC.prsm_cell = [headerRow; GLT_CC.prsm_cell];                     % Merge with Real Data
      excelFileName = fullfile(pathname, [filename(1:end-4) '.xlsx']);
      xlswrite(excelFileName, GLT_CC.prsm_cell);                            % Write the cell array to an Excel spreadsheet
      T_Rsummary = array2table(GLT_CC.Rsummary, 'VariableNames', {'Time (s)', 'Mean_Displacement(µm)', 'STDEV_Displacement (µm)'});
      writetable(T_Rsummary, excelFileName, 'Sheet', 'Rsummary');
      disp(['Data saved to Excel file: ' excelFileName]);
      clear data_temp;   
           
 
catch err
     disp('error');
     errorMessage = sprintf('Error in function %s() at line %d.\n\nError Message:\n%s', err.stack(1).name, err.stack(1).line, err.message);                  
     fprintf(1, '%s\n', errorMessage);    
end
