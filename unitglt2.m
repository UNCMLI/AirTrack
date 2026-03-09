%% unitglt2
% Compute velocity, displacement, and direction from a segment of a 2D trajectory.
%
% This function analyzes a selected window of (x,y,t) data and returns:
%   v  – vector velocity (complex number: magnitude = fitted speed, direction = net motion)
%   R  – regression fit quality (from linear fit of radial distance vs. time)
%   D  – displacement over the window (complex number)
%   ua – unit direction vector (complex unit-length direction of net motion)
%
% METHOD
% -------
% 1. Subtracts the initial (x,y) of the window to recenter motion.
% 2. Converts the trajectory to polar coordinates (r,θ).
% 3. Computes net displacement as a complex number.
% 4. Defines a unit direction vector from the end‑point.
% 5. Performs linear regression of radial distance vs. time to obtain speed.
% 6. Constructs velocity and displacement vectors aligned with the motion direction.
%
% INPUTS
% -------
% xV, yV : full track x and y coordinates
% tV     : full track time vector
% window : index range selecting the segment of interest
%
% OUTPUTS
% --------
% v  : complex velocity vector (units: distance/time)
% R  : regression statistic (often R²)
% D  : complex displacement vector over the window
% ua : complex unit vector indicating motion direction
%
% NOTE
% ----
% This function assumes monotonic time and non-zero net displacement
% within the window. Used by AirTrack for MCC, pulse, and
% recoil kinematic calculations.

function [v,R,D,ua] =unitglt2(xV,yV,tV,window)

% try
    x = xV(window);
    y = yV(window);
    t = tV(window);

    [th,r]=cart2pol(x-x(1),y-y(1));
    utemp = r(end)*exp(1i*th(end)); 
    ua = utemp/abs(utemp); 
    
    [vtemp,R,~] = lin_reg(t-t(1),r-r(1));

    v = abs(vtemp)*ua;
    D = utemp*ua; 
