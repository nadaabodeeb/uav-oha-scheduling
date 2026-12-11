%% UAV V7 - ROUND-ROBIN WITH HYSTERESIS (Reviewer 2, item 5), about 5-10 minutes
% Adds policy 17, an explicit round-robin scheduler with association hysteresis,
% and runs it with LOF (3), OHA (5) and ablation B (7) on the SAME seeds as V7:
% main scenario, load sweep and the reassociation-loss settings. The LOF, OHA
% and B numbers below must equal those in RESULTS_V7.txt.
% Press Run. OUTPUT: UAV_V7_RESULTS/RR_RESULTS.txt  <-- send this file back
clear; clc; close all;
%% ======================= PARAMETERS =====================================
p.quick=false;                 % true = 4 seeds, for a fast test of the script
p.K=3; p.T=40; p.failSlot=15;
p.uav=[250 300 120; 850 300 120; 570 930 120];
p.areaX=1150; p.areaY=1200; p.emFrac=0.35;
p.N=110; p.failedCount=1; p.RB=18;
p.bandwidthMHz=10; p.efficiency=0.68;
p.freqMHz=2000; p.txPowerdBm=30; p.noiseFiguredB=7;
p.interfFactor=0.08; p.maxSpectralEff=5.5; p.minSINRdB=-5;
p.demandEmergencyMbps=0.60; p.demandOrdinaryMbps=0.35;
p.videoFrac=0; p.videoMbps=2.0;          % heterogeneous emergency demand
p.ageWeight=12; p.switchCost=3; p.seedBase=42000;
% OHA terms (method 5 and its variants); defaults reproduce V6 exactly
p.ohaSwPen=3; p.ohaStick=1; p.stepBonus=3; p.faBonus=3;
% reassociation model: loss in slots for a user whose previous UAV FAILED,
% and for a handover between two WORKING UAVs; V6 = 1 and 1
p.lossFailure=1; p.lossHealthy=1; p.switchConsumes=true;
p.ordReserve=0;                          % method 13 only
p.pfTc=20; p.pfFloor=0.05;               % proportional fair
p.mwAlphaE=10; p.mwAlphaO=1; p.mwQ=0.2; p.mwV=50;  % AoI Max-Weight
% factorial ablation (method 16)
p.facAge='log'; p.facW=12; p.facStep=3; p.facSw=true;
if p.quick, nRep=4; else, nRep=30; end
hasILP = license('test','Optimization_Toolbox') && exist('intlinprog','file')==2;

names={'Strongest-SINR','Emergency-first','Longest-outage-first (LOF)',...
 'Emergency + link-efficient','OHA (proposed)','A: OHA without age',...
 'B: LOF + stickiness','Proportional fair (PF)','Emergency + PF',...
 'AoI Max-Weight (thr.-constrained)','C: OHA, linear age','OHA, failure-aware switching',...
 'OHA + ordinary reserve','D: OHA without 16/c','Per-slot optimum (ILP)','Factorial variant','Round-robin + hysteresis'};
metricNames={'EmergencyQoS_pct','D95_s','Throughput_Mbps','Reassoc_pct',...
 'OrdinaryQoS_pct','NeverServed_pct','MeanLongestOut_s'};
NS=numel(metricNames);

outDir=fullfile(pwd,'UAV_V7_RESULTS'); if ~exist(outDir,'dir'),mkdir(outDir);end
rep=fopen(fullfile(outDir,'RR_RESULTS.txt'),'w'); assert(rep>0,'Cannot open file');
fprintf(rep,'Round-robin + hysteresis check, nRep=%d, t=%.4f\n',nRep,tq(nRep)); tic;
setRR=[3 5 7 17];
%% main scenario (seed offset 0, as V7 section 1)
[mu,hw,S]=runSet(p,setRR,0,nRep,NS,false);
printTable(rep,sprintf('MAIN: N=%d, |E|=%d, bound %.2f %%',p.N,nEm(p),bound(p)),names,setRR,mu,hw,metricNames);
printPaired(rep,S,setRR,5,17,names,metricNames,nRep);
printPaired(rep,S,setRR,17,3,names,metricNames,nRep);
printPaired(rep,S,setRR,17,7,names,metricNames,nRep);
fprintf('Main done (%.0f s)\n',toc);
%% load sweep (seed offsets as V7 section 2)
loads=[60 90 110 140 170];
fprintf(rep,'\n==== LOAD SWEEP\n');
for a=1:numel(loads)
    px=p; px.N=loads(a);
    [mu,hw,S]=runSet(px,setRR,2000+100*a,nRep,NS,false);
    printTable(rep,sprintf('N=%d, |E|=%d, bound=%.2f %%',loads(a),nEm(px),bound(px)),names,setRR,mu,hw,metricNames);
    printPaired(rep,S,setRR,5,17,names,metricNames(1:2),nRep);
    fprintf('Load %d done (%.0f s)\n',loads(a),toc);
end
%% reassociation-loss settings (seed offsets as V7 section 3)
cfg={'V6 model: 1 slot for every switch, units used',1,1,true;
     'Failure 1 slot; healthy handover 0.1 slot',1,0.1,true;
     'Failure 1 slot; healthy handover 0',1,0,true};
fprintf(rep,'\n==== REASSOCIATION-LOSS SETTINGS\n');
for Nx=[110 170]
    for c=1:size(cfg,1)
        px=p; px.N=Nx; px.lossFailure=cfg{c,2}; px.lossHealthy=cfg{c,3}; px.switchConsumes=cfg{c,4};
        [mu,hw,S]=runSet(px,setRR,10000+Nx,nRep,NS,false);
        printTable(rep,sprintf('N=%d | %s',Nx,cfg{c,1}),names,setRR,mu,hw,metricNames);
        printPaired(rep,S,setRR,5,17,names,metricNames(1:2),nRep);
        printPaired(rep,S,setRR,17,3,names,metricNames(1:2),nRep);
    end
end
fprintf(rep,'\nTotal run time %.0f s\n',toc);
fclose(rep);
fprintf('\nRR CHECK FINISHED. Send the file %s\n',fullfile(outDir,'RR_RESULTS.txt'));

%% ======================= LOCAL FUNCTIONS ================================
function [mu,hw,S,TS,cst]=runSet(p,methods,seedOffset,nRep,NS,keepSeries)
    M=numel(methods); S=zeros(nRep,M,NS); cst=zeros(M,2);
    TS=zeros(p.T,M); if ~keepSeries, TS=[]; end
    for sd=1:nRep
        if seedOffset==0, seed=p.seedBase+sd; else, seed=p.seedBase+seedOffset+sd; end
        scene=buildScene(p,seed);
        for i=1:M
            [series,summary,audit]=simulate(p,scene,methods(i));
            S(sd,i,:)=reshape(summary,[1 1 NS]);
            cst(i,:)=cst(i,:)+[audit.cost1 audit.costAll];
            assert(audit.invalid==0 && audit.maxUsedRB<=p.RB,'AUDIT FAILURE');
            if keepSeries, TS(:,i)=TS(:,i)+series(:,1)/nRep; end
        end
    end
    mu=reshape(mean(S,1),[M NS]);
    hw=reshape(tq(nRep)*std(S,0,1)/sqrt(nRep),[M NS]);
end

function t=tq(n)  % two-sided 95% t quantile for n paired seeds
    tab=[12.706 4.303 3.182 2.776 2.571 2.447 2.365 2.306 2.262 2.228 ...
         2.201 2.179 2.160 2.145 2.131 2.120 2.110 2.101 2.093 2.086 ...
         2.080 2.074 2.069 2.064 2.060 2.056 2.052 2.048 2.045 2.042];
    df=n-1; if df>=1 && df<=30, t=tab(df); else, t=1.96; end
end

function E=nEm(p), E=max(1,min(p.N,round(p.N*p.emFrac))); end
function b=bound(p), b=min(100,100*(p.K-p.failedCount)*p.RB/nEm(p)); end
function s=ternary(c,a,b), if c, s=a; else, s=b; end, end

function scene=buildScene(p,seed)   % identical to V6
    rng(seed,'twister');N=p.N;K=p.K;T=p.T;
    E=max(1,min(N,round(N*p.emFrac)));
    scene.isEmergency=false(N,1);
    perm=randperm(N);scene.isEmergency(perm(1:E))=true;
    xy=[p.areaX*rand(N,1),p.areaY*rand(N,1)];
    hot=rand(N,1)<0.50;          % hotspot: Gaussian, std 240 m (x) and 200 m (y)
    xy(hot,1)=min(p.areaX,max(0,820+240*randn(nnz(hot),1)));
    xy(hot,2)=min(p.areaY,max(0,350+200*randn(nnz(hot),1)));
    shadow=3*randn(N,K);
    scene.sinr=zeros(T,N,K); scene.active=true(T,N); scene.online=true(T,K);
    scene.tie=rand(T,N,K);
    if p.failedCount>0, scene.online(p.failSlot:end,2:(1+p.failedCount))=false; end
    bwRbHz=p.bandwidthMHz*1e6/p.RB;
    noiseMw=10^((-174+10*log10(bwRbHz)+p.noiseFiguredB)/10);
    txRbDbm=p.txPowerdBm-10*log10(p.RB);
    for t=1:T
        if t>1
            xy=xy+4*randn(N,2);            % random walk, std 4 m per axis per slot
            xy(:,1)=min(p.areaX,max(0,xy(:,1))); xy(:,2)=min(p.areaY,max(0,xy(:,2)));
            shadow=0.94*shadow+1.0*randn(N,K);
        end
        scene.active(t,~scene.isEmergency)=rand(1,nnz(~scene.isEmergency))<0.96;
        rx=zeros(N,K);
        for k=1:K
            horizontal=hypot(xy(:,1)-p.uav(k,1),xy(:,2)-p.uav(k,2));
            d=hypot(horizontal,p.uav(k,3));
            elev=atan2d(p.uav(k,3),max(horizontal,1));      % degrees
            probLOS=1./(1+9.61*exp(-0.16*(elev-9.61)));
            fspl=32.44+20*log10(p.freqMHz)+20*log10(d/1000);
            pl=fspl+probLOS+18*(1-probLOS)+shadow(:,k);
            rx(:,k)=10.^((txRbDbm-pl)/10);
        end
        rx(:,~scene.online(t,:))=0; tot=sum(rx,2);
        for k=1:K
            sir=rx(:,k)./(noiseMw+p.interfFactor*(tot-rx(:,k)));
            vals=10*log10(max(sir,realmin));
            if ~scene.online(t,k),vals(:)=-Inf;end
            scene.sinr(t,:,k)=vals';
        end
    end
end

function score=ohaScore(p,crit,aa,cc,sn,sw,same,prevFailed,form,w,step,effW,failureAware,swPen,stick)
    switch form
        case 'log',  ageTerm=w.*log1p(aa);
        case 'lin',  ageTerm=w.*aa;
        otherwise,   ageTerm=zeros(size(aa));
    end
    if failureAware
        swEff=sw.*double(~prevFailed); fa=p.faBonus*double(prevFailed);
    else
        swEff=sw; fa=0;
    end
    score=1000*crit+crit.*(ageTerm+step*(aa>=5))+effW./cc+sn/15-swPen*swEff+stick*same+fa;
end

function score=policyScore(p,method,crit,aa,cc,sn,sw,same,prevFailed,rate,avgR,debt)
    switch method
        case 1, score=sn+5./cc;
        case 2, score=1000*crit+sn+2./cc;
        case 3, score=1000*crit+15*crit.*aa+sn/10;
        case 4, score=1000*crit+18./cc+sn/12-2*sw;
        case {5,13,15}
            score=1000*crit+crit.*(p.ageWeight.*log1p(aa)+p.stepBonus*(aa>=5))+16./cc+sn/15-p.ohaSwPen*sw+p.ohaStick*same;
        case 6, score=1000*crit+16./cc+sn/15-p.switchCost*sw+same;
        case 7, score=1000*crit+15*crit.*aa+sn/10-p.switchCost*sw+same;
        case 8, score=rate./max(avgR,p.pfFloor)+sn/1000;
        case 9, score=1000*crit+rate./max(avgR,p.pfFloor)+sn/1000;
        case 10 % Kadota-Sinha-Modiano Max-Weight index with throughput debt
            h=aa+1; alpha=p.mwAlphaO+(p.mwAlphaE-p.mwAlphaO)*crit;
            score=alpha.*h.*(h+2)+p.mwV*max(debt,0)+sn/1000;
        case 11, score=ohaScore(p,crit,aa,cc,sn,sw,same,prevFailed,'lin',12,0,16,false,p.ohaSwPen,p.ohaStick);
        case 12, score=ohaScore(p,crit,aa,cc,sn,sw,same,prevFailed,'log',p.ageWeight,p.stepBonus,16,true,p.ohaSwPen,p.ohaStick);
        case 14, score=ohaScore(p,crit,aa,cc,sn,sw,same,prevFailed,'log',p.ageWeight,p.stepBonus,0,false,p.ohaSwPen,p.ohaStick);
        case 16, score=ohaScore(p,crit,aa,cc,sn,sw,same,prevFailed,p.facAge,p.facW,p.facStep,16,false,3*p.facSw,1*p.facSw);
        otherwise, error('Unknown method %d',method);
    end
end

function [series,summary,audit]=simulate(p,scene,method)
    N=p.N;K=p.K;T=p.T; isEm=scene.isEmergency; E=nnz(isEm);
    associated=zeros(N,1);age=zeros(N,1);afterAge=zeros(N,1);
    maxPostOut=zeros(N,1);prevSuccess=false(N,1);
    series=zeros(T,4);bad=0;maxRB=0; hoCount=0;userSlots=0; cnt1=0; cntAll=0;
    avgR=0.05*ones(N,1); debt=zeros(N,1);
    sinceSched=zeros(N,1);   % method 17: slots since the user was last SCHEDULED (not delivered)
    target=p.demandOrdinaryMbps*ones(N,1); target(isEm)=p.demandEmergencyMbps;
    if p.videoFrac>0
        ei=find(isEm); nv=ceil(p.videoFrac*numel(ei)); target(ei(1:nv))=p.videoMbps;
    end
    qReq=p.mwQ*double(~isEm);
    emCap=floor((1-p.ordReserve)*p.RB);
    for t=1:T
        active=logical(scene.active(t,:))'; online=logical(scene.online(t,:));
        SINR=reshape(scene.sinr(t,:,:),[N K]);
        rbRate=(p.bandwidthMHz/p.RB)*p.efficiency*min(log2(1+10.^(SINR/10)),p.maxSpectralEff);
        rbRate(~isfinite(rbRate))=0;
        costs=ceil(repmat(target,1,K)./max(rbRate,1e-12));
        costs(~isfinite(SINR) | SINR<p.minSINRdB)=Inf;
        allocation=zeros(N,1); rbUsed=zeros(K,1); emUsed=zeros(K,1); busy=false(N,1);
        doGreedy=true;
        if method==15
            [allocation,rbUsed,okILP]=ilpSlot(p,N,K,active,online,costs,SINR,rbRate,associated,age,isEm,scene.tie(t,:,:),avgR,debt);
            doGreedy=~okILP;
            if ~okILP, allocation(:)=0; rbUsed(:)=0; end
        end
        if doGreedy
            for it=1:(K*p.RB+N)
                eligible=repmat(active & ~busy,1,K) & repmat(online,N,1) & ...
                    costs<=repmat(p.RB-rbUsed',N,1);
                if method==13
                    eligible=eligible & (repmat(~isEm,1,K) | costs<=repmat(emCap-emUsed',N,1));
                end
                [uu,jj]=find(eligible);
                if isempty(uu),break;end
                idx=sub2ind([N K],uu,jj);
                cc=costs(idx); sn=SINR(idx); critical=double(isEm(uu));
                same=double(associated(uu)==jj);
                switching=double(associated(uu)>0 & associated(uu)~=jj);
                prevFailed=false(size(uu)); hasPrev=associated(uu)>0;
                prevFailed(hasPrev)=~online(associated(uu(hasPrev)));
                aa=min(age(uu),35);
                if method==17
                    % Round-robin with association hysteresis (Reviewer 2, item 5):
                    % class priority, then the user scheduled least recently (cyclic order,
                    % fixed user index breaks ties); channel-blind; for the chosen user the
                    % current UAV-BS is kept whenever it can serve (hysteresis), otherwise
                    % the strongest available UAV-BS is taken.
                    score=1000*critical+100*min(sinceSched(uu),35)+20*(1-(uu-1)/N)+0.05*same+sn/10000;
                else
                    score=policyScore(p,method,critical,aa,cc,sn,switching,same,prevFailed,rbRate(idx),avgR(uu),debt(uu));
                end
                score=score+1e-7*(1-scene.tie(t,sub2ind([N K],uu,jj))');
                [~,best]=max(score);
                u=uu(best); j=jj(best); charge=cc(best);
                if ~p.switchConsumes && switching(best)>0
                    L=p.lossHealthy; if prevFailed(best), L=p.lossFailure; end
                    if L>=1, charge=0; end
                end
                allocation(u)=j; busy(u)=true; rbUsed(j)=rbUsed(j)+charge;
                if isEm(u), emUsed(j)=emUsed(j)+charge; end
            end
        end
        assert(all(rbUsed<=p.RB),'RB exceeded');
        maxRB=max(maxRB,max(rbUsed));
        selected=find(allocation>0);
        if any(~active(selected)),bad=bad+1;end
        for k=1:K, if ~online(k),bad=bad+nnz(allocation==k);end, end
        switched=false(N,1);
        switched(selected)=associated(selected)>0 & associated(selected)~=allocation(selected);
        lossVec=zeros(N,1);
        if any(switched)
            sIdx=find(switched); prevOn=online(associated(sIdx));
            lossVec(sIdx)=p.lossHealthy; lossVec(sIdx(~prevOn))=p.lossFailure;
        end
        delivered=false(N,1); userRate=zeros(N,1);
        if ~isempty(selected)
            links=sub2ind([N K],selected,allocation(selected));
            if t>=p.failSlot
                cSel=costs(links); cnt1=cnt1+nnz(cSel==1); cntAll=cntAll+numel(cSel);
            end
            effRate=costs(links).*rbRate(links).*(1-lossVec(selected));
            delivered(selected)=effRate>=target(selected);
            userRate(selected)=min(effRate,target(selected)).*double(delivered(selected));
            associated(selected)=allocation(selected);
        end
        hoCount=hoCount+nnz(switched); userSlots=userSlots+nnz(active);
        loss=active & prevSuccess & ~delivered;
        if t>=p.failSlot
            afterAge(isEm)=afterAge(isEm)+double(~delivered(isEm));
            afterAge(delivered & isEm)=0;
            maxPostOut=max(maxPostOut,afterAge);
        end
        age(active)=age(active)+double(~delivered(active)); age(delivered)=0;
        sinceSched(active)=sinceSched(active)+1; sinceSched(selected)=0;
        avgR=(1-1/p.pfTc)*avgR+(1/p.pfTc)*userRate;
        debt(active)=max(0,debt(active)+qReq(active)-double(delivered(active)));
        eGood=100*nnz(delivered & isEm)/E;
        normalGood=100*nnz(delivered & ~isEm)/max(1,nnz(active & ~isEm));
        series(t,:)=[eGood,sum(userRate),100*nnz(loss)/max(1,nnz(active & prevSuccess)),normalGood];
        prevSuccess=delivered;
    end
    rngPost=p.failSlot:T; window=T-p.failSlot+1;
    summary=[mean(series(rngPost,1)), percentileBase(maxPostOut(isEm),95), mean(series(rngPost,2)),...
        100*hoCount/max(1,userSlots), mean(series(rngPost,4)),...
        100*mean(maxPostOut(isEm)>=window), mean(maxPostOut(isEm))];
    audit.invalid=bad; audit.maxUsedRB=maxRB; audit.cost1=cnt1; audit.costAll=cntAll;
end

function [allocation,rbUsed,ok]=ilpSlot(p,N,K,active,online,costs,SINR,rbRate,associated,age,isEm,tieSlice,avgR,debt)
    % Per-slot optimum of the OHA objective under constraints (3)-(4).
    allocation=zeros(N,1); rbUsed=zeros(K,1); ok=false;
    eligible=repmat(active,1,K) & repmat(online,N,1) & costs<=p.RB;
    [uu,jj]=find(eligible);
    if isempty(uu), ok=true; return; end
    idx=sub2ind([N K],uu,jj);
    cc=costs(idx); sn=SINR(idx); critical=double(isEm(uu));
    same=double(associated(uu)==jj);
    switching=double(associated(uu)>0 & associated(uu)~=jj);
    prevFailed=false(size(uu)); hasPrev=associated(uu)>0;
    prevFailed(hasPrev)=~online(associated(uu(hasPrev)));
    aa=min(age(uu),35);
    score=policyScore(p,15,critical,aa,cc,sn,switching,same,prevFailed,rbRate(idx),avgR(uu),debt(uu));
    score=score+1e-7*(1-tieSlice(1,idx)');
    nP=numel(uu);
    A=[sparse(uu,(1:nP)',1,N,nP); sparse(jj,(1:nP)',cc,K,nP)];
    b=[ones(N,1); p.RB*ones(K,1)];
    try
        opts=optimoptions('intlinprog','Display','off','RelativeGapTolerance',0,'AbsoluteGapTolerance',1e-6);
        [x,~,flag]=intlinprog(-score,1:nP,A,b,[],[],zeros(nP,1),ones(nP,1),opts);
        if flag<=0 || isempty(x), return; end
        sel=find(x>0.5);
        allocation(uu(sel))=jj(sel);
        rbUsed=accumarray(jj(sel),cc(sel),[K 1]);
        ok=true;
    catch
        ok=false;
    end
end

function printTable(fid,header,names,methods,mu,hw,metricNames)
    fprintf(fid,'\n%s\n%-36s',header,'Method');
    for k=1:numel(metricNames), fprintf(fid,'%23s',metricNames{k}); end
    fprintf(fid,'\n');
    for i=1:numel(methods)
        fprintf(fid,'%-36s',names{methods(i)});
        for k=1:numel(metricNames), fprintf(fid,'%12.3f +/-%7.3f',mu(i,k),hw(i,k)); end
        fprintf(fid,'\n');
    end
end

function printPaired(fid,S,methods,a,b,names,metricNames,nRep)
    ia=find(methods==a,1); ib=find(methods==b,1);
    if isempty(ia) || isempty(ib), return; end
    fprintf(fid,'Paired: %s MINUS %s (mean [95%% t-CI])\n',names{a},names{b});
    for k=1:numel(metricNames)
        d=S(:,ia,k)-S(:,ib,k); m=mean(d); e=tq(nRep)*std(d)/sqrt(numel(d));
        fprintf(fid,'  %-20s %10.4f [%10.4f, %10.4f]\n',metricNames{k},m,m-e,m+e);
    end
end

function r=percentileBase(vec,percent)
    a=sort(vec(:)); n=numel(a); if n==0,r=NaN;return;end
    i=1+(n-1)*percent/100; lo=floor(i);hi=ceil(i);
    r=a(lo)+(i-lo)*(a(hi)-a(lo));
end
function s=sanitizeOne(name), s=regexprep(name,'[^A-Za-z0-9]','_'); end
function saveCSV(path,headers,data)
    f=fopen(path,'w'); assert(f>0,'Unable to open CSV output file');
    fprintf(f,'%s',headers{1}); for j=2:numel(headers), fprintf(f,',%s',headers{j}); end
    fprintf(f,'\n');
    for i=1:size(data,1)
        fprintf(f,'%.8g',data(i,1)); for j=2:size(data,2), fprintf(f,',%.8g',data(i,j)); end
        fprintf(f,'\n');
    end
    fclose(f);
end

