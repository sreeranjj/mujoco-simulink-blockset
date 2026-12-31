classdef tSensorTiming < matlab.unittest.TestCase
% Tests that the MuJoCo S-function outputs sensors for the current time step.
%
% Build the blockset first, then run from the repository root with:
%   >> runtests('tests/tSensorTiming.m')
%
% The test simulates tests/models/sensorTiming.slx. Its MuJoCo model has a
% clock sensor that reports MuJoCo's own time, so it shows whether the sensors
% are late and whether MuJoCo advances exactly one step per Simulink step.

    properties (Constant)
        Model = 'sensorTiming'
    end

    properties (TestParameter)
        % One file per MuJoCo integrator
        xmlFile = struct( ...
            'Euler', 'pendulum.xml', ...
            'RK4', 'pendulum_RK4.xml', ...
            'implicit', 'pendulum_implicit.xml', ...
            'implicitfast', 'pendulum_implicitfast.xml')
    end

    methods (TestMethodSetup)
        function loadModel(testCase)
            import matlab.unittest.fixtures.PathFixture
            import matlab.unittest.fixtures.WorkingFolderFixture

            testFolder = fileparts(mfilename('fullpath'));
            blocksFolder = fullfile(fileparts(testFolder), 'blocks');
            testCase.applyFixture(PathFixture(blocksFolder));
            testCase.applyFixture(PathFixture(fullfile(testFolder, 'models')));
            testCase.applyFixture(WorkingFolderFixture); % for Simulink cache files

            testCase.assertEqual(exist('mj_sfun', 'file'), 3, ...
                'mj_sfun is not built. Run build from the tools folder first.');

            if ~bdIsLoaded(testCase.Model)
                load_system(testCase.Model);
                testCase.addTeardown(@() close_system(testCase.Model, 0));
            end
        end
    end

    methods (Test)
        function clockSensorMatchesSimulinkTime(testCase, xmlFile)
            [time, clock] = testCase.simulate(xmlFile);

            testCase.assertGreaterThan(numel(time), 1);
            testCase.verifyEqual(clock, time, 'AbsTol', 1e-9, ...
                'MuJoCo time and Simulink time do not match.');
        end

        function orientationIsValidAtStart(testCase)
            [~, ~, quat] = testCase.simulate('pendulum.xml');

            testCase.verifyEqual(norm(quat(1, :)), 1, 'AbsTol', 1e-9, ...
                'The orientation at t = 0 is not a unit quaternion.');
        end
    end

    methods (Access = private)
        function [time, clock, quat] = simulate(testCase, xmlFile)
            in = Simulink.SimulationInput(testCase.Model);
            in = in.setVariable('xmlFile', xmlFile, 'Workspace', testCase.Model);
            out = sim(in);

            time = out.sensors.Time;
            data = squeeze(out.sensors.Data);
            if size(data, 1) ~= numel(time)
                data = data.'; % one row per time step
            end
            clock = data(:, 1);
            quat = data(:, 2:5);
        end
    end
end
