classdef tInstallTimeout < matlab.unittest.TestCase
% Tests that install.m allows enough time for its downloads.
%
% Run from the repository root with:
%   >> runtests('tests')
%
% install.m is copied to a temporary folder and run next to a fake websave.
% The fake reports the timeout it was given and then stops install, so the
% test needs no network access and never changes the MATLAB path or
% preferences.

    properties (Constant)
        MinTimeout = 60 % seconds
    end

    methods (TestMethodSetup)
        function createSandbox(testCase)
            import matlab.unittest.fixtures.WorkingFolderFixture

            repoRoot = fileparts(fileparts(mfilename('fullpath')));
            testCase.applyFixture(WorkingFolderFixture);

            copyfile(fullfile(repoRoot, 'install.m'), pwd);
            mkdir('tools');
            copyfile(fullfile(repoRoot, 'tools', 'links.json'), 'tools');

            % The current folder takes precedence over the MATLAB path, so
            % install calls this instead of the real websave.
            fakeWebsave = [
                "function websave(~, ~, options)"
                "if nargin < 3"
                "    options = weboptions; % same defaults as the real websave"
                "end"
                "error('tInstallTimeout:websaveCalled', '%g', options.Timeout);"
                "end"
                ];
            writelines(fakeWebsave, 'websave.m');
            rehash
        end
    end

    methods (Test)
        function downloadAllowsSlowConnection(testCase)
            % The default timeout of 5 seconds is too short when the
            % connection to GitHub stalls.
            testCase.assertEqual(which('websave'), fullfile(pwd, 'websave.m'), ...
                'The fake websave is not in use, so install was not run.');

            try
                install();
                testCase.assertFail('install did not call websave.');
            catch err
                if ~strcmp(err.identifier, 'tInstallTimeout:websaveCalled')
                    rethrow(err);
                end
            end

            testCase.verifyGreaterThanOrEqual(str2double(err.message), ...
                testCase.MinTimeout, 'Download timeout is too short.');
        end
    end
end
