
%%
% This is to process data from multiple csv files which may have data from
% multiple sensors.

% This file does following:
% 1) Aggregate multiple csv files into one variable
% 2) Filter based upon stability scores
% 3) Extract per sensor data and sort by time
% 4) Create per-sensor time-sorted .csv files.

% ver 1 : file is generated

%%
clc; clear; close all;

addpath('Func');

folderPath = 'E:\(04152026) Mayo Clinic Data Analysis\Arizona Campus';
files = dir(fullfile(folderPath, '*.csv'));
kk = 1;          % 1 "/" numel(files)  
allTables = cell(kk, 1);

outputFolder = fullfile(folderPath, 'filtered_sensor_exports');

if ~exist(outputFolder, 'dir')
    mkdir(outputFolder);
end

if isempty(files)
    error('No CSV files found in %s', folderPath);
end

for k = 1:kk
    fileName = fullfile(files(k).folder, files(k).name);

    % Force correct CSV import
    opts = detectImportOptions(fileName, ...
        'FileType', 'text', ...
        'Delimiter', ',');

    % Preserve original column names as much as possible
    opts.VariableNamingRule = 'preserve';

    % Force some columns to import as text
    if any(strcmp(opts.VariableNames, 'serial'))
        opts = setvartype(opts, 'serial', 'string');
    end
    if any(strcmp(opts.VariableNames, 'start_date'))
        opts = setvartype(opts, 'start_date', 'string');
    end

    T = readtable(fileName, opts);

    % Add source file column
    T.source_file = repmat(string(files(k).name), height(T), 1);

    % Append
    allTables{k} = T;
end

all_data = vertcat(allTables{:});

sensor_ids = unique(all_data.serial); % unique sensor serial number
numSensors = numel(sensor_ids);       % no. of unique sensors
sensor = struct();                    %

for i = 1:numSensors
    this_id = sensor_ids(i);

    % Rows belonging to this sensor
    idx = all_data.serial == this_id;

    % Extract and sort by time
    T_sensor = all_data(idx, :);
    T_sensor = sortrows(T_sensor, 'start_date');

    % You can add conditions here for sorting data
    % Filter low stability data
    idx_valid = (T_sensor.stability_HR > 80) & (T_sensor.stability_BR > 80);
    T_filt = T_sensor(idx_valid, :);

    % Filtered data based upon conditions
    sensor(i).table_filt = T_filt;

    fprintf('Sensor %d / %d: %s -> total: %d rows, filtered: %d rows\n', ...
        i, numSensors, this_id, height(T_sensor), height(T_filt));

    T_sensor_filt = sensor(i).table_filt;
    T_sensor_filt = sortrows(T_sensor_filt, 'start_date');

    % Skip empty filtered tables
    if isempty(T_sensor_filt) || height(T_sensor_filt) == 0
        fprintf('Sensor %s: no filtered data to export.\n', this_id);
        continue;
    end

    % Format dates for file name
    startStr = string(datetime(strrep(T_sensor_filt.start_date(1),' UTC',''), ...
        'InputFormat','yyyy-MM-dd HH:mm:ss.SSS'), 'yyyyMMdd_HHmmss');

    endStr   = string(datetime(strrep(T_sensor_filt.start_date(end),' UTC',''), ...
        'InputFormat','yyyy-MM-dd HH:mm:ss.SSS'), 'yyyyMMdd_HHmmss');

    baseFileName = sprintf('%s_%s_to_%s_stability80plus', ...
        this_id, startStr, endStr);

    csvFile  = fullfile(outputFolder, [baseFileName '.csv']);
    % xlsxFile = fullfile(outputFolder, [baseFileName '.xlsx']);

    % Optional: remove helper datetime column if you do not want it exported
    % T_out = removevars(T_export, 't');

    % Keep it included
    T_out = T_sensor_filt;

    % Write files
    writetable(T_out, csvFile);
    % writetable(T_out, xlsxFile);

    fprintf('Exported sensor %s:\n', sensor(i).serial);
    fprintf('  %s\n', csvFile);
    % fprintf('  %s\n', xlsxFile);
end