/**
 * The race chart's touch behaviour, served as /assets/race.js (the page's
 * only script; the chart still renders without it). Drag across the chart
 * for a crosshair with each night's running totals; tap a line to focus
 * that player, tap again to clear.
 */
export const RACE_JS = `(function(){
var NS="http://www.w3.org/2000/svg";
function el(n,a,p){var e=document.createElementNS(NS,n);for(var k in a)e.setAttribute(k,a[k]);if(p)p.appendChild(e);return e;}
function fmt(c,g){var a=Math.abs(c),n=a%100?(a/100).toFixed(2):String(a/100);return(c<0?"-":c>0?"+":"")+g+n;}
function esc(s){return String(s).replace(/[&<>"]/g,function(ch){return{"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;"}[ch];});}
document.querySelectorAll(".race[data-race]").forEach(function(box){
  var D=JSON.parse(box.getAttribute("data-race")),svg=box.querySelector("svg");
  if(!svg||!D.x.length)return;
  var lines={};svg.querySelectorAll("[data-k]").forEach(function(e){(lines[e.getAttribute("data-k")]=lines[e.getAttribute("data-k")]||[]).push(e);});
  var top=D.y0,bot=D.y1;
  var cross=el("path",{stroke:"currentColor","stroke-width":"1",opacity:"0",d:""},svg);
  var dots=el("g",{},svg);
  var tip=document.createElement("div");tip.className="tip";tip.hidden=true;box.appendChild(tip);
  var focus=null,idx=-1;
  function apply(){
    D.p.forEach(function(p){(lines[p.k]||[]).forEach(function(e){
      if(!e.dataset.o)e.dataset.o=e.getAttribute("opacity")||"1";
      if(!e.dataset.w&&e.tagName==="path")e.dataset.w=e.getAttribute("stroke-width");
      var on=!focus||focus===p.k;
      e.setAttribute("opacity",focus?(on?"1":"0.08"):e.dataset.o);
      if(e.tagName==="path")e.setAttribute("stroke-width",focus===p.k?"3.2":e.dataset.w);
    });});
  }
  function shown(i){
    var live=D.p.filter(function(p){return p.v[i]!==null;}).sort(function(a,b){return b.v[i]-a.v[i];});
    if(focus)return{rows:live.filter(function(p){return p.k===focus;}),gap:-1};
    if(live.length<=6)return{rows:live,gap:-1};
    return{rows:live.slice(0,3).concat(live.slice(-3)),gap:3};
  }
  function show(i){
    idx=i;var x=D.x[i],s=shown(i);
    cross.setAttribute("d","M"+x+" "+top+"V"+bot);cross.setAttribute("opacity",".35");
    dots.innerHTML="";
    s.rows.forEach(function(p){el("circle",{cx:x,cy:p.y[i],r:"3.6",fill:p.c,stroke:"var(--s)","stroke-width":"1.5"},dots);});
    var h='<b>'+esc(D.d[i])+'</b>';
    s.rows.forEach(function(p,j){
      if(j===s.gap)h+='<span class="more">…</span>';
      var ch=i>0&&p.v[i-1]!==null?p.v[i]-p.v[i-1]:p.v[i];
      h+='<span class="r"><i style="background:'+p.c+'"></i><span class="n">'+esc(p.n)+'</span><span class="'+(p.v[i]<0?"dn":"up")+'">'+fmt(p.v[i],D.g)+'</span>'+(focus?'<span class="ch">'+(ch?fmt(ch,D.g):"")+'</span>':'')+'</span>';
    });
    tip.innerHTML=h;tip.hidden=false;
    var bw=box.clientWidth,sx=svg.getBoundingClientRect().width/D.w,px=x*sx+svg.offsetLeft,tw=tip.offsetWidth;
    tip.style.left=Math.max(4,Math.min(bw-tw-4,px<bw/2?px+12:px-tw-12))+"px";
  }
  function hide(){idx=-1;tip.hidden=true;cross.setAttribute("opacity","0");dots.innerHTML="";}
  function at(ev){
    var pt=svg.createSVGPoint();pt.x=ev.clientX;pt.y=ev.clientY;
    var q=pt.matrixTransform(svg.getScreenCTM().inverse()),best=0;
    for(var i=1;i<D.x.length;i++)if(Math.abs(D.x[i]-q.x)<Math.abs(D.x[best]-q.x))best=i;
    return{i:best,y:q.y};
  }
  var start=null,moved=false;
  svg.addEventListener("pointerdown",function(ev){start=[ev.clientX,ev.clientY];moved=false;show(at(ev).i);});
  svg.addEventListener("pointermove",function(ev){
    if(start&&Math.hypot(ev.clientX-start[0],ev.clientY-start[1])>6)moved=true;
    if(start||ev.pointerType==="mouse")show(at(ev).i);
  });
  svg.addEventListener("pointerup",function(ev){
    var a=at(ev);
    if(start&&!moved){
      var near=null,dist=18;
      D.p.forEach(function(p){var y=p.y[a.i];if(y!==null&&Math.abs(y-a.y)<dist){dist=Math.abs(y-a.y);near=p.k;}});
      focus=near&&near!==focus?near:null;apply();show(a.i);
    }else if(ev.pointerType!=="mouse")hide();
    start=null;
  });
  svg.addEventListener("pointercancel",function(){start=null;hide();});
  svg.addEventListener("pointerleave",function(ev){if(ev.pointerType==="mouse")hide();});
});
document.querySelectorAll(".race[data-bars]").forEach(function(box){
  var D=JSON.parse(box.getAttribute("data-bars")),svg=box.querySelector("svg");
  if(!svg||!D.x.length)return;
  var tip=document.createElement("div");tip.className="tip";tip.hidden=true;box.appendChild(tip);
  var bars=svg.querySelectorAll("rect.b"),sel=-1;
  function show(i){
    sel=i;bars.forEach(function(r,j){r.setAttribute("opacity",j===i?"1":"0.35");});
    tip.innerHTML='<b>'+esc(D.d[i])+'</b><span class="r"><span class="n">'+esc(D.bil)+' '+D.bi[i]+'</span><span class="'+(D.v[i]<0?"dn":"up")+'">'+fmt(D.v[i],D.g)+'</span></span>';
    tip.hidden=false;
    var bw=box.clientWidth,px=D.x[i]*svg.getBoundingClientRect().width/D.w+svg.offsetLeft,tw=tip.offsetWidth;
    tip.style.left=Math.max(4,Math.min(bw-tw-4,px<bw/2?px+12:px-tw-12))+"px";
  }
  function hide(){sel=-1;tip.hidden=true;bars.forEach(function(r){r.removeAttribute("opacity");});}
  function at(ev){var pt=svg.createSVGPoint();pt.x=ev.clientX;pt.y=ev.clientY;var q=pt.matrixTransform(svg.getScreenCTM().inverse()),best=0;
    for(var i=1;i<D.x.length;i++)if(Math.abs(D.x[i]-q.x)<Math.abs(D.x[best]-q.x))best=i;return best;}
  var down=false;
  svg.addEventListener("pointerdown",function(ev){down=true;var i=at(ev);if(i===sel&&ev.pointerType!=="mouse"){hide();down=false;}else show(i);});
  svg.addEventListener("pointermove",function(ev){if(down||ev.pointerType==="mouse")show(at(ev));});
  svg.addEventListener("pointerup",function(){down=false;});
  svg.addEventListener("pointercancel",function(){down=false;hide();});
  svg.addEventListener("pointerleave",function(ev){if(ev.pointerType==="mouse")hide();});
});
})();`;

/** Content tag for the script URL, so a changed script is never served stale. */
export const RACE_V = (() => {
  let h = 5381;
  for (let i = 0; i < RACE_JS.length; i++) h = ((h * 33) ^ RACE_JS.charCodeAt(i)) >>> 0;
  return h.toString(36);
})();
