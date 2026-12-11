%% UAV-CONFERENCE V6: OUTAGE-HISTORY-AWARE (OHA) EMERGENCY RADIO SCHEDULING
% Standalone MATLAB R2018a+ (base MATLAB, no toolboxes needed).
% System-level SYNTHETIC Monte Carlo experiment, NOT measured 5G NR.
% The proposed policy is a transparent greedy heuristic, NOT AI/ML/DRL.
%
% CHANGES FROM V5 (methods 1-6 and all random seeds are UNCHANGED, so the
% V5 numbers for methods 1-6 are reproduced exactly):
%  1. Method 7 added: Longest-outage-first + the same association terms
%     as OHA (-switchCost*switching + same). Separates the effect of
%     association stickiness from the effect of outage history.
%  2. Two extra metrics: % of emergency users never served after the
%     failure, and mean longest post-failure outage.
%  3. Diagnostic: share of post-failure allocations that need exactly 1 unit.
%  4. Capacity bound (K-failed)*RB/|E| printed for every load.
%  5. All results (mean +/- 95% CI, paired differences) written to ONE
%     file: RESULTS_FOR_PAPER.txt  <-- send this file back.
%  6. Paper figures: 4 representative methods, 95% CI error bars,
%     no in-figure titles (captions go in the paper), 300-dpi PNG + .fig.
clear; clc; close all;

%% Parameters (identical to V5)
p.quick=false;                   % true = 4 replications for a fast test
p.K=3; p.T=40; p.failSlot=15;
p.uav=[250 300 120; 850 300 120; 570 930 120]; % x,y,h in meters
p.areaX=1150;p.areaY=1200; p.emFrac=0.35;
p.N=110; p.failedCount=1; p.RB=18;  % 18 orthogonal allocation units/UAV
p.bandwidthMHz=10; p.efficiency=0.68;
p.freqMHz=2000; p.txPowerdBm=30; p.noiseFiguredB=7;
p.interfFactor=0.08; p.maxSpectralEff=5.5; p.minSINRdB=-5;
p.demandEmergencyMbps=0.60; p.demandOrdinaryMbps=0.35;
p.switchOutageSlots=1;          % assumed reassociation interruption (slot)
p.ageWeight=12; p.switchCost=3; p.seedBase=42000;
if p.quick, nRep=4; else, nRep=30; end

names={'Strongest-SINR','Emergency-first','Longest-outage-first',...
       'Emergency + link-efficient','OHA (proposed)','OHA without age',...
       'LOF + stickiness'};
M=numel(names); cols=lines(M);
paperSel=[1 3 4 5];             % methods drawn in paper figures
iLOF=3; iLINK=4; iOHA=5; iNOAGE=6; iLOFS=7;
metricNames={'EmergencyQoS_pct','D95_s','Throughput_Mbps',...
    'Reassoc_pct','OrdinaryQoS_pct','NeverServed_pct','MeanLongestOut_s'};
NS=numel(metricNames);

outDir=fullfile(pwd,'UAV_V6_RESULTS');
if ~exist(outDir,'dir'),mkdir(outDir);end
rep=fopen(fullfile(outDir,'RESULTS_FOR_PAPER.txt'),'w');
assert(rep>0,'Cannot open results file');
fprintf(rep,'UAV V6 results. Synthetic system-level simulation. nRep=%d\n',nRep);
fprintf(rep,'Metrics are post-failure (slots %d-%d). CI = mean +/- 1.96*sd/sqrt(n).\n',p.failSlot,p.T);
fprintf(rep,'Methods: %s\n',strjoin(names,' | '));

%% ===================== MAIN SCENARIO (N=110, 1 failure) =================
main=zeros(nRep,M,p.T,4); mainSummary=zeros(nRep,M,NS);
cost1=zeros(1,M); costAll=zeros(1,M);
for sd=1:nRep
    scene=buildScene(p,p.seedBase+sd);
    for m=1:M
        [series,summary,audit]=simulate(p,scene,m);
        main(sd,m,:,:)=reshape(series,[1 1 p.T 4]);
        mainSummary(sd,m,:)=reshape(summary,[1 1 NS]);
        cost1(m)=cost1(m)+audit.cost1; costAll(m)=costAll(m)+audit.costAll;
        assert(audit.invalid==0 && audit.maxUsedRB<=p.RB,'AUDIT FAILURE');
    end
end
E=max(1,min(p.N,round(p.N*p.emFrac)));
fprintf(rep,'\n================ MAIN SCENARIO: N=%d, |E|=%d, failed UAVs=%d ================\n',...
    p.N,E,p.failedCount);
fprintf(rep,'Capacity bound on emergency QoS after failure: (K-failed)*RB/|E| = %d/%d = %.2f %%\n',...
    (p.K-p.failedCount)*p.RB,E,min(100,100*(p.K-p.failedCount)*p.RB/E));
muM=reshape(mean(mainSummary,1),[M NS]);
hwM=reshape(1.96*std(mainSummary,0,1)/sqrt(nRep),[M NS]);
printTable(rep,'All methods (mean +/- 95% CI half-width):',names,muM,hwM,metricNames);
printPaired(rep,mainSummary,iOHA,iLOF,names,metricNames);
printPaired(rep,mainSummary,iOHA,iLOFS,names,metricNames);
printPaired(rep,mainSummary,iLOFS,iLOF,names,metricNames);
printPaired(rep,mainSummary,iOHA,iLINK,names,metricNames);
printPaired(rep,mainSummary,iOHA,iNOAGE,names,metricNames);
printPaired(rep,mainSummary,iLINK,iNOAGE,names,metricNames);
fprintf(rep,'\nDistinct per-seed D95 values, OHA: %s\n',num2str(unique(mainSummary(:,iOHA,2))'));
fprintf(rep,'\nShare of post-failure allocations needing exactly 1 unit:\n');
for m=1:M
    fprintf(rep,'  %-30s %7.2f %%  (%d of %d)\n',names{m},100*cost1(m)/max(1,costAll(m)),cost1(m),costAll(m));
end

% Per-seed CSV (all methods, all metrics)
hdr={'Seed'}; dat=(1:nRep)';
for m=1:M
    for k=1:NS
        hdr{end+1}=sprintf('%s_%s',sanitizeOne(names{m}),metricNames{k}); %#ok<SAGROW>
        dat=[dat mainSummary(:,m,k)]; %#ok<AGROW>
    end
end
saveCSV(fullfile(outDir,'Main_PerSeed_AllMethods.csv'),hdr,dat);

% Fig. 1: emergency QoS over time (paper methods)
f=figure('Color','w'); hold on;
for m=paperSel
    z=reshape(main(:,m,:,1),[nRep p.T]);
    plot(1:p.T,mean(z,1),'Color',cols(m,:),'LineWidth',1.6);
end
plot([p.failSlot p.failSlot],[0 100],'k--','LineWidth',1.2);
legend([names(paperSel) {'Failure, slot 15'}],'Location','southwest');
xlabel('Time slot');ylabel('Emergency QoS satisfaction (%)');
grid on; box on; ylim([0 100]); set(gca,'FontSize',10);
saveFig(f,outDir,'Fig1_EmergencyQoS_vs_Time');
series=(1:p.T)';
for m=1:M
    series=[series mean(reshape(main(:,m,:,1),[nRep p.T]),1)']; %#ok<AGROW>
end
saveCSV(fullfile(outDir,'TimeSeries_EmergencyQoS.csv'),makeHeaders('TimeSlot',names),series);

%% ===================== LOAD SWEEP =======================================
loads=[60 90 110 140 170];
[muL,hwL]=runSweep(p,'N',loads,2000,M,NS,nRep);
fprintf(rep,'\n================ LOAD SWEEP ================\n');
for a=1:numel(loads)
    Ea=max(1,min(loads(a),round(loads(a)*p.emFrac)));
    printTable(rep,sprintf('N=%d, |E|=%d, capacity bound=%.2f %%',loads(a),Ea,...
        min(100,100*(p.K-p.failedCount)*p.RB/Ea)),names,...
        reshape(muL(a,:,:),[M NS]),reshape(hwL(a,:,:),[M NS]),metricNames);
end
figLabels={'Emergency QoS satisfaction (%)','P95 longest emergency outage (s)',...
    'Delivered throughput (Mb/s)','Reassociations per active user-slot (%)',...
    'Ordinary QoS satisfaction (%)','Emergency users never served after failure (%)',...
    'Mean longest emergency outage (s)'};
for z=1:NS
    y=reshape(muL(:,:,z),[numel(loads) M]); h=reshape(hwL(:,:,z),[numel(loads) M]);
    plotSel(loads,y,h,names,cols,paperSel,'Number of ground users',figLabels{z},...
        outDir,sprintf('FigLoad_%s',metricNames{z}));
    saveCSV(fullfile(outDir,sprintf('Load_%s.csv',metricNames{z})),makeHeaders('GroundUsers',names),[loads(:) y]);
end
% Reassociation figure with the stickiness comparator (for RQ3)
y=reshape(muL(:,:,4),[numel(loads) M]); h=reshape(hwL(:,:,4),[numel(loads) M]);
plotSel(loads,y,h,names,cols,[iLOF iLINK iOHA iLOFS],'Number of ground users',figLabels{4},...
    outDir,'FigLoad_Reassoc_withStickiness');

%% ===================== EMERGENCY-SHARE SWEEP =============================
mixes=[0.20 0.35 0.50 0.65];
[muX,hwX]=runSweep(p,'emFrac',mixes,4000,M,NS,nRep);
fprintf(rep,'\n================ EMERGENCY-SHARE SWEEP (N=%d) ================\n',p.N);
for a=1:numel(mixes)
    printTable(rep,sprintf('Emergency share=%.0f %%',100*mixes(a)),names,...
        reshape(muX(a,:,:),[M NS]),reshape(hwX(a,:,:),[M NS]),metricNames);
end
y=reshape(muX(:,:,2),[numel(mixes) M]); h=reshape(hwX(:,:,2),[numel(mixes) M]);
plotSel(100*mixes,y,h,names,cols,paperSel,'Emergency users (% of all users)',figLabels{2},...
    outDir,'FigShare_D95');

%% ===================== FAILURE-SEVERITY SWEEP ============================
failures=0:2;
[muF,hwF]=runSweep(p,'failedCount',failures,6000,M,NS,nRep);
fprintf(rep,'\n================ FAILURE-SEVERITY SWEEP (N=%d) ================\n',p.N);
for a=1:numel(failures)
    printTable(rep,sprintf('Failed UAV-BSs=%d',failures(a)),names,...
        reshape(muF(a,:,:),[M NS]),reshape(hwF(a,:,:),[M NS]),metricNames);
end
y=reshape(muF(:,:,1),[numel(failures) M]); h=reshape(hwF(:,:,1),[numel(failures) M]);
plotSel(failures,y,h,names,cols,paperSel,'Number of failed UAV-BSs',figLabels{1},...
    outDir,'FigFailure_QoS');

%% ===================== AGE-WEIGHT SWEEP (OHA only, 30 paired scenes) ======
weights=[0 3 6 12 20 32];
wMu=zeros(numel(weights),NS); wHw=zeros(numel(weights),NS);
for a=1:numel(weights)
    px=p; px.ageWeight=weights(a); r=zeros(nRep,NS);
    for sd=1:nRep
        scene=buildScene(px,p.seedBase+8000+sd); % same scenes for all weights
        [~,r0,audit]=simulate(px,scene,iOHA); r(sd,:)=r0;
        assert(audit.invalid==0 && audit.maxUsedRB<=px.RB,'AUDIT FAILURE');
    end
    wMu(a,:)=mean(r,1); wHw(a,:)=1.96*std(r,0,1)/sqrt(nRep);
end
fprintf(rep,'\n================ AGE-WEIGHT SWEEP (OHA, %d paired scenes) ================\n',nRep);
fprintf(rep,'%6s %22s %22s %22s %22s\n','w','EmergencyQoS_pct','D95_s','Throughput_Mbps','NeverServed_pct');
for a=1:numel(weights)
    fprintf(rep,'%6g',weights(a));
    for k=[1 2 3 6], fprintf(rep,'%13.3f +/-%6.3f',wMu(a,k),wHw(a,k)); end
    fprintf(rep,'\n');
end
f=figure('Color','w'); hold on;
errorbar(wMu(:,3),wMu(:,2),wHw(:,2),'o-','LineWidth',1.5);
for a=1:min(2,numel(weights))   % w=0 and w=3 labelled individually
    text(wMu(a,3),wMu(a,2),sprintf('  w=%g',weights(a)),'FontSize',9);
end
if numel(weights)>2              % w>=6 points nearly coincide: one label
    text(wMu(3,3),wMu(3,2)+0.8,sprintf('w = %s',strjoin(arrayfun(@num2str,weights(3:end),...
        'UniformOutput',false),', ')),'FontSize',9);
end
xlabel('Delivered throughput (Mb/s)');ylabel(figLabels{2});
grid on; box on; set(gca,'FontSize',10);
saveFig(f,outDir,'FigWeight_Tradeoff');
saveCSV(fullfile(outDir,'Weight_Sweep.csv'),[{'AgeWeight'} metricNames],[weights(:) wMu]);

fclose(rep);
fprintf('\nV6 FINISHED. All allocation audits passed.\n');
fprintf('Send this file back: %s\n',fullfile(outDir,'RESULTS_FOR_PAPER.txt'));

%% ======================= LOCAL FUNCTIONS ================================
function [mu,hw]=runSweep(p,field,values,seedOffset,M,NS,nRep)
    A=numel(values); mu=zeros(A,M,NS); hw=zeros(A,M,NS);
    for a=1:A
        px=p; px.(field)=values(a); r=zeros(nRep,M,NS);
        for sd=1:nRep
            scene=buildScene(px,p.seedBase+seedOffset+100*a+sd); % same seeds as V5
            for m=1:M
                [~,r0,audit]=simulate(px,scene,m);
                r(sd,m,:)=reshape(r0,[1 1 NS]);
                assert(audit.invalid==0 && audit.maxUsedRB<=px.RB,'AUDIT FAILURE');
            end
        end
        mu(a,:,:)=mean(r,1);
        hw(a,:,:)=1.96*std(r,0,1)/sqrt(nRep);
    end
end

function scene=buildScene(p,seed)
    rng(seed,'twister');N=p.N;K=p.K;T=p.T;
    E=max(1,min(N,round(N*p.emFrac)));
    scene.isEmergency=false(N,1);
    perm=randperm(N);scene.isEmergency(perm(1:E))=true;
    xy=[p.areaX*rand(N,1),p.areaY*rand(N,1)];
    hot=rand(N,1)<0.50;          % hotspot next to UAV 2 (the one that fails)
    xy(hot,1)=min(p.areaX,max(0,820+240*randn(nnz(hot),1)));
    xy(hot,2)=min(p.areaY,max(0,350+200*randn(nnz(hot),1)));
    shadow=3*randn(N,K);
    scene.sinr=zeros(T,N,K);
    scene.active=true(T,N);
    scene.online=true(T,K);
    scene.tie=rand(T,N,K);
    if p.failedCount>0
        scene.online(p.failSlot:end,2:(1+p.failedCount))=false;
    end
    bwRbHz=p.bandwidthMHz*1e6/p.RB;
    noiseDbm=-174+10*log10(bwRbHz)+p.noiseFiguredB;
    noiseMw=10^(noiseDbm/10);
    txRbDbm=p.txPowerdBm-10*log10(p.RB);
    for t=1:T
        if t>1
            xy=xy+4*randn(N,2);
            xy(:,1)=min(p.areaX,max(0,xy(:,1)));
            xy(:,2)=min(p.areaY,max(0,xy(:,2)));
            shadow=0.94*shadow+1.0*randn(N,K);
        end
        scene.active(t,~scene.isEmergency)=rand(1,nnz(~scene.isEmergency))<0.96;
        rx=zeros(N,K);
        for k=1:K
            horizontal=hypot(xy(:,1)-p.uav(k,1),xy(:,2)-p.uav(k,2));
            d=hypot(horizontal,p.uav(k,3));
            elev=atan2d(p.uav(k,3),max(horizontal,1));
            probLOS=1./(1+9.61*exp(-0.16*(elev-9.61)));
            fspl=32.44+20*log10(p.freqMHz)+20*log10(d/1000);
            pl=fspl+probLOS+18*(1-probLOS)+shadow(:,k);
            rx(:,k)=10.^((txRbDbm-pl)/10);
        end
        rx(:,~scene.online(t,:))=0;
        tot=sum(rx,2);
        for k=1:K
            sir=rx(:,k)./(noiseMw+p.interfFactor*(tot-rx(:,k)));
            vals=10*log10(max(sir,realmin));
            if ~scene.online(t,k),vals(:)=-Inf;end
            scene.sinr(t,:,k)=vals';
        end
    end
end

function [series,summary,audit]=simulate(p,scene,method)
    N=p.N;K=p.K;T=p.T; isEm=scene.isEmergency; E=nnz(isEm);
    associated=zeros(N,1);age=zeros(N,1);afterAge=zeros(N,1);
    maxPostOut=zeros(N,1);prevSuccess=false(N,1);
    series=zeros(T,4);bad=0;maxRB=0;
    hoCount=0;userSlots=0; cnt1=0; cntAll=0;
    target=p.demandOrdinaryMbps*ones(N,1);
    target(isEm)=p.demandEmergencyMbps;
    for t=1:T
        active=logical(scene.active(t,:))';online=logical(scene.online(t,:));
        SINR=reshape(scene.sinr(t,:,:),[N K]);
        rbRate=(p.bandwidthMHz/p.RB)*p.efficiency*...
            min(log2(1+10.^(SINR/10)),p.maxSpectralEff);
        rbRate(~isfinite(rbRate))=0;
        costs=ceil(repmat(target,1,K)./max(rbRate,1e-12));
        costs(~isfinite(SINR) | SINR<p.minSINRdB)=Inf;
        allocation=zeros(N,1); rbUsed=zeros(K,1); busy=false(N,1);
        for slot=1:(K*p.RB)
            eligible=repmat(active & ~busy,1,K) & ...
                repmat(online,N,1) & ...
                costs<=repmat(p.RB-rbUsed',N,1);
            [uu,jj]=find(eligible);
            if isempty(uu),break;end
            idx=sub2ind([N K],uu,jj);
            cc=costs(idx);sn=SINR(idx);
            critical=double(isEm(uu));
            same=double(associated(uu)==jj);
            switching=double(associated(uu)>0 & associated(uu)~=jj);
            aa=min(age(uu),35);
            switch method
                case 1 % throughput-driven reference without emergency priority
                    score=sn+5./cc;
                case 2 % critical class, channel-aware but oblivious to age
                    score=1000*critical+sn+2./cc;
                case 3 % longest-outage-first (AoI-style greedy) comparator
                    score=1000*critical+15*critical.*aa+sn/10;
                case 4 % emergency class, radio-efficiency and load
                    score=1000*critical+18./cc+sn/12-2*switching;
                case 5 % OHA: age + radio cost + association stickiness
                    score=1000*critical+critical.*(p.ageWeight.*log1p(aa)+...
                        3*(aa>=5))+16./cc+sn/15-p.switchCost*switching+same;
                case 6 % ablation: OHA without outage history
                    score=1000*critical+16./cc+sn/15-p.switchCost*switching+same;
                case 7 % ablation: LOF + the same association terms as OHA
                    score=1000*critical+15*critical.*aa+sn/10-p.switchCost*switching+same;
                otherwise
                    error('Unknown method %d',method);
            end
            % deterministic tie break fixed by scene, not algorithm
            score=score+1e-7*(1-scene.tie(t,sub2ind([N K],uu,jj))');
            [~,best]=max(score);
            u=uu(best);j=jj(best);
            allocation(u)=j;busy(u)=true;rbUsed(j)=rbUsed(j)+cc(best);
        end
        assert(all(rbUsed<=p.RB),'RB exceeded');
        maxRB=max(maxRB,max(rbUsed));
        selected=find(allocation>0);
        if any(~active(selected)),bad=bad+1;end
        for k=1:K
            if ~online(k),bad=bad+nnz(allocation==k);end
        end
        switched=false(N,1);
        switched(selected)=associated(selected)>0 & associated(selected)~=allocation(selected);
        % A reassigned user consumes its units but receives no service this slot.
        delivered=false(N,1);userRate=zeros(N,1);
        if ~isempty(selected)
            links=sub2ind([N K],selected,allocation(selected));
            if t>=p.failSlot
                cSel=costs(links); cnt1=cnt1+nnz(cSel==1); cntAll=cntAll+numel(cSel);
            end
            possibleRate=costs(links).*rbRate(links);
            delivered(selected)=~switched(selected) & possibleRate>=target(selected);
            userRate(selected)=min(possibleRate,target(selected)).*double(delivered(selected));
            associated(selected)=allocation(selected);
        end
        hoCount=hoCount+nnz(switched);
        userSlots=userSlots+nnz(active);
        loss=active & prevSuccess & ~delivered;
        if t>=p.failSlot
            afterAge(isEm)=afterAge(isEm)+double(~delivered(isEm));
            afterAge(delivered & isEm)=0;
            maxPostOut=max(maxPostOut,afterAge);
        end
        age(active)=age(active)+double(~delivered(active));
        age(delivered)=0;
        eGood=100*nnz(delivered & isEm)/E;
        normalGood=100*nnz(delivered & ~isEm)/max(1,nnz(active & ~isEm));
        series(t,:)=[eGood,sum(userRate),...
            100*nnz(loss)/max(1,nnz(active & prevSuccess)),normalGood];
        prevSuccess=delivered;
    end
    rngPost=p.failSlot:T; window=T-p.failSlot+1;
    summary=[mean(series(rngPost,1)),...
        percentileBase(maxPostOut(isEm),95),...
        mean(series(rngPost,2)),...
        100*hoCount/max(1,userSlots),...
        mean(series(rngPost,4)),...
        100*mean(maxPostOut(isEm)>=window),...
        mean(maxPostOut(isEm))];
    audit.invalid=bad;audit.maxUsedRB=maxRB;
    audit.cost1=cnt1; audit.costAll=cntAll;
end

function printTable(fid,header,names,mu,hw,metricNames)
    fprintf(fid,'\n%s\n%-30s',header,'Method');
    for k=1:numel(metricNames), fprintf(fid,'%23s',metricNames{k}); end
    fprintf(fid,'\n');
    for m=1:numel(names)
        fprintf(fid,'%-30s',names{m});
        for k=1:numel(metricNames)
            fprintf(fid,'%12.3f +/-%7.3f',mu(m,k),hw(m,k));
        end
        fprintf(fid,'\n');
    end
end

function printPaired(fid,S,a,b,names,metricNames)
    fprintf(fid,'\nPaired: %s MINUS %s  (mean [95%% CI])\n',names{a},names{b});
    for k=1:numel(metricNames)
        d=S(:,a,k)-S(:,b,k); [mm,lo,hi]=pairedCI(d);
        fprintf(fid,'  %-20s %10.4f [%10.4f, %10.4f]\n',metricNames{k},mm,lo,hi);
    end
end

function plotSel(xs,y,h,names,cols,sel,xl,yl,outDir,fname)
    fig=figure('Color','w'); hold on;
    mk={'o','s','^','d','v','x','+'}; ls={'-','--','-.',':','-','--','-.'};
    for m=sel  % distinct marker + line style so overlapping curves stay visible in print
        errorbar(xs,y(:,m),h(:,m),[mk{m} ls{m}],'LineWidth',1.5,'Color',cols(m,:),'MarkerSize',6);
    end
    xlabel(xl); ylabel(yl); grid on; box on; set(gca,'FontSize',10);
    set(gca,'XTick',xs);
    ylv=ylim; if ylv(1)<0, ylim([0 ylv(2)]); end
    legend(names(sel),'Location','best');
    saveFig(fig,outDir,fname);
end

function saveFig(fig,outDir,fname)
    print(fig,fullfile(outDir,[fname '.png']),'-dpng','-r300');
    savefig(fig,fullfile(outDir,[fname '.fig']));
end

function r=percentileBase(vec,percent)
    a=sort(vec(:)); n=numel(a); if n==0,r=NaN;return;end
    i=1+(n-1)*percent/100; lo=floor(i);hi=ceil(i);
    r=a(lo)+(i-lo)*(a(hi)-a(lo));
end

function [avg,lo,hi]=pairedCI(d)
    avg=mean(d); err=1.96*std(d)/sqrt(numel(d));
    lo=avg-err;hi=avg+err;
end

function s=sanitizeOne(name)
    s=regexprep(name,'[^A-Za-z0-9]','_');
end

function headers=makeHeaders(prefix,names)
    headers=[{prefix},cellfun(@sanitizeOne,names,'UniformOutput',false)];
end

function saveCSV(path,headers,data)
    f=fopen(path,'w');
    assert(f>0,'Unable to open CSV output file');
    for j=1:numel(headers)
        if j>1,fprintf(f,',');end
        fprintf(f,'%s',headers{j});
    end
    fprintf(f,'\n');
    for i=1:size(data,1)
        fprintf(f,'%.8g',data(i,1));
        for j=2:size(data,2)
            fprintf(f,',%.8g',data(i,j));
        end
        fprintf(f,'\n');
    end
    fclose(f);
end
