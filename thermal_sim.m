S = defaultSettings();
[S.x, S.y, S.dx, S.dy] = buildGrid(S.Lx, S.Ly, S.Nx, S.Ny);
S.T = S.Tamb * ones(S.Nx, S.Ny);

[fig, H] = buildGUI(S);

D.S = S;
D.H = H;
guidata(fig, D);

refreshPlots(fig);

function S = defaultSettings()
    S.Lx = 0.20;  
    S.Ly = 0.15;

    S.Nx = 41;    
    S.Ny = 31;
    
    S.rho = 2700;
    S.Cp = 900;
    
    S.h   = 15;
    S.epsilon = 0.85;
    S.Tamb = 293.15;

    S.dt  = 0.5;
    S.tmax = 60;

    S.radThresh = 373.15;
    S.gsTol = 1e-4; 
    S.gsMaxIter = 4000;

    S.probes   = struct('i',{},'j',{},'hist',{});
    S.sources  = struct('i',{},'j',{},'amp',{});
    S.chillers = struct('i',{},'j',{},'T',{});
    S.placeMode = 'probe';

    S.t = 0; 
    S.timeHist = []; 
    S.energyHist = [];

    S.calibT = [280 300 320 340 360 380 400 420 440 460];
    S.calibK = [148 150 151 149 145 139 131 121 109  95];

    S.sigmaSB = 5.670374419e-8;
end

function [x,y,dx,dy] = buildGrid(Lx,Ly,Nx,Ny)
    x = linspace(0,Lx,Nx);
    y = linspace(0,Ly,Ny);
    dx = Lx/(Nx-1);
    dy = Ly/(Ny-1);
end

function [fig,H] = buildGUI(S)
    fig = figure('Name','Heat Conduction Simulator', 'Position',[80 40 1100 760], 'WindowButtonDownFcn',@onMouseDown);

    H.axHeat = axes('Parent',fig,'Units','pixels','Position',[360 410 680 300]);
    H.axTemp = axes('Parent',fig,'Units','pixels','Position',[360 75 680 260]);

    H.hImg = imagesc(H.axHeat, [S.x(1) S.x(end)], [S.y(1) S.y(end)], S.T');
    axis(H.axHeat,'xy');
    axis(H.axHeat,'equal','tight');

    colormap(H.axHeat,'turbo');
    cb = colorbar(H.axHeat); ylabel(cb,'T(K)');
    hold(H.axHeat,'on');

    [Xq,Yq] = meshgrid(S.x, S.y);
    H.hQuiv = quiver(H.axHeat, Xq, Yq, zeros(size(Xq)), zeros(size(Yq)), 'k');

    H.hProbeMarkers = plot(H.axHeat, nan, nan, 'wo','MarkerFaceColor','w','MarkerSize',6);
    H.hChillMarkers = plot(H.axHeat, nan, nan, 'c^','MarkerFaceColor','c','MarkerSize',6);
    H.hSrcMarkers   = plot(H.axHeat, nan, nan, 'rp','MarkerFaceColor','r','MarkerSize',9);

    xlabel(H.axHeat,'x(m)'); 
    ylabel(H.axHeat,'y(m)');
    title(H.axHeat,'Heat Flow');
    hold(H.axHeat,'off');

    H.hProbeLines = plot(H.axTemp, nan, nan);
    hold(H.axTemp,'off');
    ylabel(H.axTemp,'Probe Temperature (K)');
    xlabel(H.axTemp,'t (s)'); grid(H.axTemp,'on');
    title(H.axTemp,'Probe Temperature History');

    H.panel = uipanel('Parent',fig,'Title','Parameters','Units','pixels', 'Position',[10 10 270 730]);

    H.field = {'Lx (m)','Lx'; 
        'Ly (m)','Ly'; 
        'Nx','Nx'; 
        'Ny','Ny';
        'rho (kg/m^3)','rho'; 
        'Cp (J/kgK)','Cp'; 
        'h (W/m^2.K)','h';
        'epsilon','epsilon'; 
        'T_amb (K)','Tamb'; 
        'dt (s)','dt';
        't_max (s)','tmax'; 
        'Rad. thresh (K)','radThresh'};
    
    H.edits = struct();
    yPos = 690;
    for r = 1:size(H.field,1)
        uicontrol(H.panel,'Style','text','String',H.field{r,1}, 'Position',[10 yPos 140 18],'HorizontalAlignment','left');
        
        fieldName = H.field{r,2};
        fieldValue = S.(fieldName);
        H.edits.(fieldName) = uicontrol(H.panel,'Style','edit','String',num2str(fieldValue),'Position',[155 yPos 100 22]);
        yPos = yPos - 28;
    end

    uicontrol(H.panel,'Style','text','String','Source amp (W/m^3)','Position',[10 yPos 140 18],'HorizontalAlignment','left');
    H.edSrcAmp = uicontrol(H.panel,'Style','edit','String','5e6','Position',[155 yPos 100 22]);
    yPos = yPos - 28;

    uicontrol(H.panel,'Style','text','String','Chiller temp (K)', 'Position',[10 yPos 140 18],'HorizontalAlignment','left');
    H.edChillT = uicontrol(H.panel,'Style','edit','String','280','Position',[155 yPos 100 22]);
    yPos = yPos - 36;

    H.bg = uibuttongroup(H.panel,'Units','pixels','Position',[10 yPos-70 245 90], 'Title','Select mode');
    H.rbProbe   = uicontrol(H.bg,'Style','radiobutton','String','Place Probe', 'Position',[10 46 220 18]);
    H.rbSource  = uicontrol(H.bg,'Style','radiobutton','String','Add Heat Source', 'Position',[10 26 220 18]);
    H.rbChiller = uicontrol(H.bg,'Style','radiobutton','String','Add Chiller (fixed T)', 'Position',[10 6 220 18]);
    set(H.bg,'SelectionChangedFcn',@onModeChange);

    yPos = yPos - 110;
    uicontrol(H.panel,'Style','pushbutton','String','Reset','Position',[10 yPos 245 28],'Callback',@onReset);

    yPos = yPos - 30;
    uicontrol(H.panel,'Style','pushbutton','String','Compute Steady State','Position',[10 yPos 245 28],'Callback',@onSteadyState);

    yPos = yPos - 30;
    H.btnRun = uicontrol(H.panel,'Style','pushbutton', 'String','Start Transient','Position',[10 yPos 245 28],'Callback',@onRunToggle);

    yPos = yPos - 30;
    H.timeText = uicontrol(H.panel, 'Style','text', 'String','Time = 0.00 s', 'Position',[10 yPos 245 18]);

    yPos = yPos - 20;
    H.maxTempText = uicontrol(H.panel, 'Style','text', 'String','Maximum temperature = --- K','Position',[10 yPos 245 18]);

    yPos = yPos - 20;
    H.probeTempText = uicontrol(H.panel, 'Style','text', 'String','Probe temperature = --- K','Position',[10 yPos 245 18]);

    yPos = yPos - 20;
    H.energyText = uicontrol(H.panel, 'Style','text', 'String','Energy absorbed = 0 J', 'Position',[10 yPos 245 18]);
end

function refreshPlots(fig)
    D = guidata(fig);
    S = D.S; 
    H = D.H;

    set(H.hImg, 'XData',[S.x(1) S.x(end)], 'YData',[S.y(1) S.y(end)], 'CData',S.T');
    lo = min(S.T(:));
    hi = max(S.T(:));
    clim(H.axHeat, [lo-1e-6, hi+1e-6]);

    [qx,qy] = computeFluxField(S.T, S.dx, S.dy, S.calibT, S.calibK);
    set(H.hQuiv, 'UData',qx', 'VData',qy');

    if ~isempty(S.probes)
        xProbe = S.probes.x;
        yProbe = S.probes.y;
        set(H.hProbeMarkers, 'XData',xProbe, 'YData',yProbe);

        pH = S.probes.hist;
        npt = numel(pH);
        set(H.hProbeLines, 'XData', S.timeHist(1:npt),'YData', pH(1:npt));
    else
        set(H.hProbeMarkers, 'XData',nan, 'YData',nan);
        set(H.hProbeLines, 'XData', nan, 'YData', nan);
    end

    if ~isempty(S.chillers)
        set(H.hChillMarkers, 'XData',S.x([S.chillers.i]), 'YData',S.y([S.chillers.j]));
    else
        set(H.hChillMarkers, 'XData',nan, 'YData',nan);
    end

    if ~isempty(S.sources)
        set(H.hSrcMarkers, 'XData',S.x([S.sources.i]), 'YData',S.y([S.sources.j]));
    else
        set(H.hSrcMarkers, 'XData',nan, 'YData',nan);
    end

    E = totalEnergy(S.T, S.Tamb, S.rho, S.Cp, S.dx, S.dy);
    
    set(H.timeText, 'String', sprintf('Time = %.2f s', S.t));
    
    mt = max(S.T(:));
    set(H.maxTempText, 'String', sprintf('Max_T = %.2f K', mt));
    
    if ~isempty(S.probes)
        pt = bilinearFromGrid(S.T, S.x, S.y, S.probes.x, S.probes.y);
        set(H.probeTempText, 'String', sprintf('Probe_T = %.2f K', pt));   
    else
        set(H.probeTempText, 'String', 'Probe_T =  K');
    end
    
    set(H.energyText, 'String', sprintf('Energy absorbed = %f J', E));
    drawnow;
end

function onModeChange(src, evt)
    fig = ancestor(src,'figure');
    D = guidata(fig);
    if evt.NewValue == D.H.rbProbe
        D.S.placeMode = 'probe';
    elseif evt.NewValue == D.H.rbSource
        D.S.placeMode = 'source';
    else
        D.S.placeMode = 'chiller';
    end
    guidata(fig, D);
end

function onMouseDown(fig, ~)
    D = guidata(fig);

    if gca ~= D.H.axHeat
        return;
    end
    
    pt = get(D.H.axHeat,'CurrentPoint');
    xm = pt(1,1); 
    ym = pt(1,2);

    if xm < D.S.x(1) || xm > D.S.x(end) || ym < D.S.y(1) || ym > D.S.y(end)
        return;
    end

    [ii,jj] = nearestNode(D.S.x, D.S.y, xm, ym);

    switch D.S.placeMode
        case 'probe'
            probe.x = xm;
            probe.y = ym;
        
            timePts = numel(D.S.timeHist);
            probe.hist = nan(1, timePts);
        
            D.S.probes = probe;

        case 'source'
            amp = str2double(get(D.H.edSrcAmp,'String'));
            D.S.sources(end+1) = struct('i',ii,'j',jj,'amp',amp);
            
        case 'chiller'
            Tc = str2double(get(D.H.edChillT,'String'));
            D.S.chillers(end+1) = struct('i',ii,'j',jj,'T',Tc);
            D.S.T(ii,jj) = Tc;
    end

    guidata(fig, D);
    refreshPlots(fig);
end

function onReset(src, ~)
    fig = ancestor(src,'figure');
    D = guidata(fig);
    for r = 1:size(D.H.field,1)
        name = D.H.field{r,2};
        D.S.(name) = str2double(get(D.H.edits.(name),'String'));
    end
    
    [D.S.x, D.S.y, D.S.dx, D.S.dy] = buildGrid(D.S.Lx, D.S.Ly, D.S.Nx, D.S.Ny);
    D.S.T = D.S.Tamb * ones(D.S.Nx, D.S.Ny);

    D.S.probes   = struct('x',{},'y',{},'hist',{});
    D.S.sources  = struct('i',{},'j',{},'amp',{});
    D.S.chillers = struct('i',{},'j',{},'T',{});

    D.S.t = 0; 
    D.S.timeHist = [];

    [Xq,Yq] = meshgrid(D.S.x, D.S.y);
    set(D.H.hQuiv, 'XData',Xq, 'YData',Yq);

    guidata(fig, D);
    refreshPlots(fig);
end

function onRunToggle(src, ~)
    fig = ancestor(src, 'figure');

    if isempty(fig) || ~isgraphics(fig)
        return;
    end

    D = guidata(fig);

    while D.S.t < D.S.tmax

        if ~isgraphics(fig)
            return;
        end

        stepTransient(fig);
        
        if ~isgraphics(fig)
            return;
        end

        D = guidata(fig);
    end
end

function onSteadyState(src, ~)
    fig = ancestor(src,'figure');
    D = guidata(fig);

    qgen = buildSourceField(D.S);
    D.S.T = gaussSeidelSteadyState(D.S.T, D.S.dx, D.S.dy, qgen, ...
        D.S.calibT, D.S.calibK, D.S.h, D.S.epsilon, D.S.sigmaSB, D.S.Tamb, ...
        D.S.radThresh, D.S.chillers, D.S.gsTol, D.S.gsMaxIter);

    guidata(fig, D);
    refreshPlots(fig);
end

function stepTransient(fig)
    D = guidata(fig);
    qgen = buildSourceField(D.S);

    D.S.T = crankNicolsonStep(D.S.T, D.S.dx, D.S.dy, D.S.dt, qgen, ...
        D.S.calibT, D.S.calibK, D.S.rho, D.S.Cp, D.S.h, D.S.epsilon, D.S.sigmaSB, ...
        D.S.Tamb, D.S.radThresh, D.S.chillers, D.S.gsTol, D.S.gsMaxIter);

    D.S.t = D.S.t + D.S.dt;

    if ~isempty(D.S.probes)
        Tval = bilinearFromGrid(D.S.T, D.S.x, D.S.y, D.S.probes.x, D.S.probes.y);
        D.S.probes.hist(end+1) = Tval; 
    end

    D.S.timeHist(end+1) = D.S.t; 
    D.S.energyHist(end+1) = totalEnergy(D.S.T, D.S.Tamb, D.S.rho, D.S.Cp, D.S.dx, D.S.dy);

    guidata(fig, D);
    refreshPlots(fig);
end

function qgen = buildSourceField(S)
    qgen = zeros(S.Nx, S.Ny);
    for s = 1:numel(S.sources)
        src = S.sources(s);
        qgen(src.i, src.j) =  src.amp;
    end
end

function [isChiller, chillT] = buildChillerMasks(chillers, Nx, Ny)
    isChiller = zeros(Nx,Ny);
    chillT = zeros(Nx,Ny);

    for c = 1:numel(chillers)
        isChiller(chillers(c).i, chillers(c).j) = 1;
        chillT(chillers(c).i, chillers(c).j) = chillers(c).T;
    end
end

function T = gaussSeidelSteadyState(T,dx,dy,qgen,calibT,calibK,h,epsilon,sigmaSB,Tamb,radThresh,chillers,tol,maxIter)
    [Nx,Ny] = size(T);
    [isChiller, chillT] = buildChillerMasks(chillers, Nx, Ny);

    for iter = 1:maxIter
        Told = T;
        k = lagrangeConductivity(calibT, calibK, T);

        for i = 1:Nx
            for j = 1:Ny
                if isChiller(i,j)
                    T(i,j) = chillT(i,j);
                    continue;
                end

                if i==1 || i==Nx || j==1 || j==Ny
                    T(i,j) = applyBoundaryNode(T,i,j,Nx,Ny,dx,dy,k(i,j), h,epsilon,sigmaSB,Tamb,radThresh);
                else
                    denom = 2/dx^2 + 2/dy^2;
                    T(i,j) = ((T(i+1,j)+T(i-1,j))/dx^2 + (T(i,j+1)+T(i,j-1))/dy^2 + qgen(i,j)/k(i,j))/denom;
                end
            end
        end
        
        if max(abs(T(:)-Told(:))) < tol
            break;
        end
    end
end

function Tnew = crankNicolsonStep(T,dx,dy,dt,qgen,calibT,calibK,rho,Cp,h,epsilon,sigmaSB,Tamb,radThresh,chillers,tol,maxIter)
    [Nx,Ny] = size(T);
    [isChiller, chillT] = buildChillerMasks(chillers, Nx, Ny);

    k = lagrangeConductivity(calibT, calibK, T);
    a = k ./ (rho*Cp);
    Told = T;
    Tnew = T;

    for iter = 1:maxIter
        Tprev = Tnew;
        for i = 1:Nx
            for j = 1:Ny
                if isChiller(i,j)
                    Tnew(i,j) = chillT(i,j);
                    continue;
                end

                if i==1 || i==Nx || j==1 || j==Ny
                    Tnew(i,j) = applyBoundaryNode(Tnew,i,j,Nx,Ny,dx,dy,k(i,j), h,epsilon,sigmaSB,Tamb,radThresh);
                else
                    lapOld = (Told(i+1,j)-2*Told(i,j)+Told(i-1,j))/dx^2 + (Told(i,j+1)-2*Told(i,j)+Told(i,j-1))/dy^2;
                    coefE = a(i,j)*dt/2;
                    denom = 1 + coefE*(2/dx^2 + 2/dy^2);
                    rhs = Told(i,j) + coefE*lapOld + coefE*( (Tnew(i+1,j)+Tnew(i-1,j))/dx^2 + (Tnew(i,j+1)+Tnew(i,j-1))/dy^2 ) + dt*qgen(i,j)/(rho*Cp);
                    Tnew(i,j) = rhs/denom;
                end
            end
        end
        
        if max(abs(Tnew(:)-Tprev(:))) < tol
            break;
        end
    end
end

function Tb = applyBoundaryNode(T,i,j,Nx,Ny,dx,dy,k,h,epsilon,sigmaSB,Tamb,radThresh)
    if i == 1
        Tn = T(2,j); 
        dn = dx;
    elseif i == Nx
        Tn = T(Nx-1,j); 
        dn = dx;
    elseif j == 1
        Tn = T(i,2); 
        dn = dy;
    elseif j == Ny
        Tn = T(i,Ny-1); 
        dn = dy;
    end

    Tguess = T(i,j);
    if Tguess > radThresh
        Tb = newtonRaphsonSurface(Tn, Tguess, k, dn, epsilon, sigmaSB, Tamb, 50, 1e-6);
    else
        Tb = (k/dn*Tn + h*Tamb) / (k/dn + h);
    end
end

function Tsurf = newtonRaphsonSurface(Tn, Tguess, k, dn, epsilon, sigmaSB, Tamb, maxIter, tol)
    Tsurf = Tguess;
    for it = 1:maxIter
        f  = (k/dn)*(Tsurf - Tn) + epsilon*sigmaSB*(Tsurf^4 - Tamb^4);
        fp = (k/dn) + 4*epsilon*sigmaSB*Tsurf^3;
        step = f/fp;
        Tsurf = Tsurf - step;
        if abs(step) < tol
            break;
        end
    end
end

function kval = lagrangeConductivity(Tdata, kdata, T)
    n = numel(Tdata);
    kval = zeros(size(T));
    for k = 1:n
        Lk = ones(size(T));
        for j = 1:n
            if j ~= k
                Lk = Lk .* ((T-Tdata(j)) / (Tdata(k)-Tdata(j)));
            end
        end
        kval = kval + kdata(k) * Lk;
    end
    kval = max(kval, 1e-3);
end

function [qx,qy] = computeFluxField(T,dx,dy,calibT,calibK)
    [Nx,Ny] = size(T);
    k = lagrangeConductivity(calibT, calibK, T);
    qx = zeros(Nx,Ny); qy = zeros(Nx,Ny);

    qx(2:Nx-1,:) = -k(2:Nx-1,:) .* (T(3:Nx,:)-T(1:Nx-2,:)) / (2*dx);
    qy(:,2:Ny-1) = -k(:,2:Ny-1) .* (T(:,3:Ny)-T(:,1:Ny-2)) / (2*dy);

    qx(1,:) = -k(1,:) .* (T(2,:)-T(1,:))/ dx;
    qx(Nx,:) = -k(Nx,:).* (T(Nx,:)-T(Nx-1,:))/ dx;
    qy(:,1) = -k(:,1).* (T(:,2)-T(:,1)) / dy;
    qy(:,Ny) = -k(:,Ny) .*(T(:,Ny)-T(:,Ny-1))/ dy;
end

function Tval = bilinearFromGrid(T,x,y,xm,ym)

    i1 = find(x <= xm, 1, 'last');
    i2 = i1+1;

    j1 = find(y <= ym, 1, 'last');
    j2 = j1+1;

    x1 = x(i1); 
    x2 = x(i2);
    y1 = y(j1); 
    y2 = y(j2);

    T11 = T(i1,j1); 
    T21 = T(i2,j1);
    T12 = T(i1,j2); 
    T22 = T(i2,j2);

    Tval =  ((x2-xm)*(y2-ym)*T11 -(x2-xm)*(y1-ym)*T12 -(xm-x1)*(ym-y2)*T21 +(xm-x1)*(ym-y1)*T22) / ((x2-x1)*(y2-y1));
end

function [ii,jj] = nearestNode(x,y,xm,ym)
    [~,ii] = min(abs(x-xm));
    [~,jj] = min(abs(y-ym));
end

function Q = totalEnergy(T,T0,rho,Cp,dx,dy)
    thickness = 1;
    dT = T - T0;
    [Nx,Ny] = size(T);
    total = 0;

    for i = 1:Nx
        for j = 1:Ny
            weight = 1;

            if i == 1 || i == Nx
                weight = weight * 0.5;
            end

            if j == 1 || j == Ny
                weight = weight * 0.5;
            end

            total = total + weight * dT(i,j);
        end
    end

    Q = rho * Cp * thickness * dx * dy * total;
end
