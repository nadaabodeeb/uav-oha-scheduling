%% UAV PAPER FIGURES (revision): draws Figs. 1-6 of the revised manuscript
% Reads ONLY the files written by UAV_Conference_V7_Revision.m / UAV_V7_FULL_RUN.m
% in the folder UAV_V7_RESULTS (same folder as this script):
%   Main_TimeSeries_EmergencyQoS.csv, Load_mean_*.csv, Load_ci_*.csv,
%   Reserve_tradeoff.csv and RESULTS_V7.txt (section 3, reassociation loss).
% Output: UAV_V7_RESULTS/PaperFigures/Fig1..Fig6 (.png at 400 dpi and .fig)
% MATLAB R2018a or newer, no toolboxes.
clear; clc; close all;

resDir=fullfile(pwd,'UAV_V7_RESULTS');
assert(exist(resDir,'dir')==7,'Folder UAV_V7_RESULTS not found next to this script.');
outDir=fullfile(resDir,'PaperFigures'); if ~exist(outDir,'dir'), mkdir(outDir); end

% one style per policy, used in every figure: {CSV column, text name, legend, colour, marker, line}
P={ 'Strongest_SINR',             'Strongest-SINR',             'Strongest-SINR',        [0.000 0.447 0.741],'o','-' ;
    'Emergency___PF',             'Emergency + PF',             'Emergency + PF',        [0.231 0.655 0.851],'x','--';
    'Longest_outage_first__LOF_', 'Longest-outage-first (LOF)', 'LOF',                   [0.851 0.635 0.106],'s','--';
    'Emergency___link_efficient', 'Emergency + link-efficient', 'Emergency + link-eff.', [0.494 0.184 0.557],'^','-.';
    'OHA__proposed_',             'OHA (proposed)',             'OHA (proposed)',        [0.302 0.541 0.122],'d','-' ;
    'B__LOF___stickiness',        'B: LOF + stickiness',        'B: LOF + stickiness',   [0.635 0.078 0.184],'v',':' };
six=1:6; four=[3 4 5 6];
set(groot,'defaultAxesFontName','Times New Roman','defaultTextFontName','Times New Roman',...
    'defaultAxesFontSize',11);

%% Fig. 1: emergency satisfaction over time (main scenario)
[hdr,M]=readCSV(fullfile(resDir,'Main_TimeSeries_EmergencyQoS.csv'));
f=newFig(5.6,4.0); hold on;
for i=six
    c=find(strcmp(hdr,P{i,1}),1); assert(~isempty(c),'Column %s missing',P{i,1});
    plot(M(:,1),M(:,c),'LineStyle',P{i,6},'Color',P{i,4},'LineWidth',1.6,'Marker',P{i,5},...
        'MarkerIndices',1:4:size(M,1),'MarkerSize',6,'MarkerFaceColor',face(i,P),'DisplayName',P{i,3});
end
plot([15 15],[0 102],'k--','LineWidth',1,'HandleVisibility','off');
text(15.4,4,'UAV 2 fails','FontSize',9);
xlabel('Time slot (1 s)'); ylabel('Emergency rate satisfaction (%)'); ylim([0 102]); grid on; box on;
legend('Location','southwest','NumColumns',2); saveFig(f,outDir,'Fig1_time');

%% Fig. 2: reassociation-interruption sensitivity (N = 110), from RESULTS_V7.txt section 3
txt=fileread(fullfile(resDir,'RESULTS_V7.txt'));
hdrs={'N=110 | Failure 1 slot; healthy handover 0',...
      'N=110 | Failure 1 slot; healthy handover 0.05 slot (50 ms)',...
      'N=110 | Failure 1 slot; healthy handover 0.1 slot',...
      'N=110 | Failure 1 slot; healthy handover 0.5 slot',...
      'N=110 | V6 model: 1 slot for every switch, units used'};
f=newFig(5.6,5.8);
ax1=subplot(2,1,1); hold on; ax2=subplot(2,1,2); hold on;
for i=four
    mu=zeros(numel(hdrs),2); ci=mu;
    for h=1:numel(hdrs), [mu(h,:),ci(h,:)]=readBlock(txt,hdrs{h},P{i,2}); end
    errorbar(ax1,1:5,mu(:,1),ci(:,1),'LineStyle',P{i,6},'Color',P{i,4},'LineWidth',1.6,'Marker',P{i,5},...
        'MarkerSize',7,'MarkerFaceColor',face(i,P),'CapSize',4,'DisplayName',P{i,3});
    errorbar(ax2,1:5,mu(:,2),ci(:,2),'LineStyle',P{i,6},'Color',P{i,4},'LineWidth',1.6,'Marker',P{i,5},...
        'MarkerSize',7,'MarkerFaceColor',face(i,P),'CapSize',4,'HandleVisibility','off');
end
lbl={'0','0.05 (50 ms)','0.1','0.5','1 (V6)'};
set(ax1,'XTick',1:5,'XTickLabel',[]); ylabel(ax1,'Emergency satisfaction (%)'); ylim(ax1,[83 92]); grid(ax1,'on'); box(ax1,'on');
legend(ax1,'Location','southwest');
set(ax2,'XTick',1:5,'XTickLabel',lbl,'YScale','log','YTick',[1 2 3 5 10 20]); ylim(ax2,[1 25]);
ylabel(ax2,'D95 (s)'); xlabel(ax2,'Interruption of a handover between working UAV-BSs (slots)'); grid(ax2,'on'); box(ax2,'on');
saveFig(f,outDir,'Fig2_handover');

%% Figs. 3-5: load sweep
loadFig(resDir,outDir,'EmergencyQoS_pct','Emergency rate satisfaction (%)','Fig3_qe_load',P,six,'southwest');
loadFig(resDir,outDir,'D95_s','D95: P95 longest post-failure outage (s)','Fig4_d95_load',P,six,'west');
loadFig(resDir,outDir,'NeverServed_pct','Emergency users never served after failure (%)','Fig5_never_load',P,six,'west');

%% Fig. 6: ordinary-user reserve trade-off
[~,R]=readCSV(fullfile(resDir,'Reserve_tradeoff.csv'));   % N, rho, QE, D95, QO, Never, ...
f=newFig(5.6,4.0); hold on;
Ns=[110 140 170]; cs={[0.302 0.541 0.122],[0.000 0.447 0.741],[0.635 0.078 0.184]}; mk={'d','o','s'}; ls={'-','--','-.'};
for n=1:3
    r=R(R(:,1)==Ns(n),:);
    plot(r(:,5),r(:,3),'LineStyle',ls{n},'Color',cs{n},'Marker',mk{n},'LineWidth',1.6,'MarkerSize',7,...
        'MarkerFaceColor',cs{n},'DisplayName',sprintf('N = %d',Ns(n)));
    for k=1:size(r,1)
        text(r(k,5)+0.3,r(k,3)+1.2,sprintf('\\rho=%g',r(k,2)),'FontSize',8);
    end
end
xlabel('Ordinary-user satisfaction (%)'); ylabel('Emergency rate satisfaction (%)'); xlim([-1 21]);
grid on; box on; legend('Location','northeast'); saveFig(f,outDir,'Fig6_reserve');

fprintf('Done. Figures saved in %s\n',outDir);

%% ======================= LOCAL FUNCTIONS ================================
function loadFig(resDir,outDir,metric,ylab,fname,P,idx,legLoc)
    [hdr,Mu]=readCSV(fullfile(resDir,['Load_mean_' metric '.csv']));
    [~,Ci]=readCSV(fullfile(resDir,['Load_ci_' metric '.csv']));
    f=newFig(5.6,4.0); hold on;
    for i=idx
        c=find(strcmp(hdr,P{i,1}),1); assert(~isempty(c),'Column %s missing',P{i,1});
        errorbar(Mu(:,1),Mu(:,c),Ci(:,c),'LineStyle',P{i,6},'Color',P{i,4},'LineWidth',1.6,'Marker',P{i,5},...
            'MarkerSize',7,'MarkerFaceColor',face(i,P),'CapSize',4,'DisplayName',P{i,3});
    end
    set(gca,'XTick',Mu(:,1)'); xlabel('Number of ground users'); ylabel(ylab);
    yl=ylim; ylim([0 yl(2)]); grid on; box on; legend('Location',legLoc);
    saveFig(f,outDir,fname);
end

function [hdr,M]=readCSV(file)
    assert(exist(file,'file')==2,'File not found: %s',file);
    fid=fopen(file,'r'); line=fgetl(fid); fclose(fid);
    hdr=strtrim(strsplit(line,','));
    M=csvread(file,1,0);
end

function [mu,ci]=readBlock(txt,header,method)
    % finds the table under 'header' in RESULTS_V7.txt and returns QE and D95 (mean, CI) of 'method'
    lines=regexp(txt,'\r?\n','split');
    h=find(strcmp(strtrim(lines),header),1);
    assert(~isempty(h),'Header not found in RESULTS_V7.txt: %s',header);
    for k=h+2:min(h+30,numel(lines))
        L=lines{k};
        if isempty(strtrim(L)), break; end
        if strncmp(L,method,numel(method)) && numel(L)>numel(method) && L(numel(method)+1)==' '
            v=str2double(regexp(L(numel(method)+1:end),'-?\d+\.\d+','match'));
            mu=v([1 3]); ci=v([2 4]); return;
        end
    end
    error('Method %s not found under %s',method,header);
end

function c=face(i,P)
    if strcmp(P{i,2},'OHA (proposed)'), c='w'; else, c=P{i,4}; end
end

function f=newFig(w,h)
    f=figure('Color','w','Units','inches','Position',[1 1 w h]);
    set(f,'PaperUnits','inches','PaperPosition',[0 0 w h],'PaperSize',[w h]);
end

function saveFig(f,outDir,name)
    print(f,fullfile(outDir,[name '.png']),'-dpng','-r400');
    savefig(f,fullfile(outDir,[name '.fig']));
end
