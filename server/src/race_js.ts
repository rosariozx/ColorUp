/**
 * The charts' touch behaviour, served as /assets/race.js (the page's only
 * script; the charts still render without it). Race chart: tap a line or a
 * name chip to follow that player. Player chart: tap a bar for that night.
 */
export const RACE_JS = `(function(){
var NS="http://www.w3.org/2000/svg";
function el(n,a,p){var e=document.createElementNS(NS,n);for(var k in a)e.setAttribute(k,a[k]);if(p)p.appendChild(e);return e;}
function fmt(c,g){var a=Math.abs(c),n=a%100?(a/100).toFixed(2):String(a/100);return(c<0?"-":c>0?"+":"")+g+n;}
function trim(n,u){var o="",w=0,a=Array.from(n);for(var i=0;i<a.length;i++){var c=a[i].codePointAt(0)>=0x2e80?2:1;if(w+c>u)return o+"\u2026";w+=c;o+=a[i];}return o;}
function esc(s){return String(s).replace(/[&<>"]/g,function(ch){return{"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;"}[ch];});}
document.querySelectorAll(".race[data-race]").forEach(function(box){
  var D=JSON.parse(box.getAttribute("data-race")),svg=box.querySelector("svg");
  if(!svg||!D.x.length)return;
  var parts={};svg.querySelectorAll("[data-k]").forEach(function(e){(parts[e.getAttribute("data-k")]=parts[e.getAttribute("data-k")]||[]).push(e);});
  var extra=el("g",{},svg);
  var focus=null,last=D.x.length-1;
  // Name chips under the chart: the easy way to pick a player in a crowd.
  var row=document.createElement("div");row.className="pk";box.appendChild(row);
  var chips={};
  D.p.forEach(function(p){
    var b=document.createElement("button");b.type="button";
    b.innerHTML='<i style="background:'+p.c+'"></i>'+esc(p.n);
    b.addEventListener("click",function(){pick(focus===p.k?null:p.k);});
    row.appendChild(b);chips[p.k]=b;
  });
  function lastOf(p){for(var i=p.v.length-1;i>=0;i--)if(p.v[i]!==null)return i;return -1;}
  function pick(k){
    focus=k;extra.innerHTML="";
    D.p.forEach(function(p){
      chips[p.k].className=k===p.k?"on":"";
      (parts[p.k]||[]).forEach(function(e){
        if(!e.dataset.o)e.dataset.o=e.getAttribute("opacity")||"1";
        if(!e.dataset.w&&e.tagName==="path")e.dataset.w=e.getAttribute("stroke-width");
        var on=!k||k===p.k,lk=e.getAttribute("class")==="lk";
        e.setAttribute("opacity",k?(on?(lk?e.dataset.o:"1"):"0.07"):e.dataset.o);
        if(e.tagName==="path"&&!lk)e.setAttribute("stroke-width",k===p.k?"3.2":e.dataset.w);
      });
    });
    if(!k)return;
    var p=D.p.filter(function(q){return q.k===k;})[0],i=lastOf(p);if(i<0)return;
    // Latest total at the line's end; the usual labels may not include this player.
    var x=D.x[i],y=p.y[i];
    el("circle",{cx:x,cy:y,r:"4",fill:p.c,stroke:"var(--s)","stroke-width":"1.5"},extra);
    if(!(parts[k]||[]).some(function(e){return e.tagName==="text";})){
      var t=el("text",{x:x+7,y:y+3.5,"font-size":"10.5","font-weight":"700",fill:p.c,"font-family":"Inter, 'Noto Sans SC', sans-serif"},extra);var tot=fmt(Math.round(p.v[i]/100)*100,"");t.textContent=trim(p.n,tot.length>5?5:7)+" ";
      var v=el("tspan",{"font-size":"9.5","font-weight":"500","font-family":"'DM Mono', ui-monospace, monospace"},t);v.textContent=tot;
      if(x+7+t.getComputedTextLength()>D.w){t.setAttribute("x",x-7);t.setAttribute("text-anchor","end");}
    }
    chips[k].scrollIntoView({block:"nearest",inline:"center",behavior:"smooth"});
  }
  // Keyboard: with a player picked, up/down steps through the standings; Esc clears.
  document.addEventListener("keydown",function(ev){
    if(!focus||box.offsetParent===null)return;
    var i=D.p.findIndex(function(q){return q.k===focus;});
    if(ev.key==="ArrowDown"||ev.key==="ArrowUp"){
      var j=Math.max(0,Math.min(D.p.length-1,i+(ev.key==="ArrowDown"?1:-1)));
      ev.preventDefault();if(j!==i)pick(D.p[j].k);
    }else if(ev.key==="Escape")pick(null);
  });
  // Tapping the chart picks the line nearest the finger (anywhere along it).
  svg.addEventListener("click",function(ev){
    var pt=svg.createSVGPoint();pt.x=ev.clientX;pt.y=ev.clientY;
    var q=pt.matrixTransform(svg.getScreenCTM().inverse()),best=null,dist=14;
    D.p.forEach(function(p){
      for(var i=0;i<D.x.length;i++){if(p.y[i]===null)continue;
        var j=i+1<D.x.length&&p.y[i+1]!==null?i+1:i;
        var x0=D.x[i],y0=p.y[i],x1=D.x[j],y1=p.y[j],dx=x1-x0,dy=y1-y0,l=dx*dx+dy*dy;
        var u=l?Math.max(0,Math.min(1,((q.x-x0)*dx+(q.y-y0)*dy)/l)):0;
        var d=Math.hypot(q.x-(x0+u*dx),q.y-(y0+u*dy));
        if(d<dist){dist=d;best=p.k;}}
    });
    pick(best&&best!==focus?best:null);
  });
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
