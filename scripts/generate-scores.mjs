import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFileSync } from 'node:child_process';
import { JSDOM } from 'jsdom';
import { Renderer, Stave, StaveNote, Formatter, Voice, Barline } from 'vexflow';

const dom = new JSDOM('<!doctype html><html><body></body></html>');
Object.assign(globalThis, { document: dom.window.document, window: dom.window,
  HTMLElement: dom.window.HTMLElement, Node: dom.window.Node });
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const names = { c: 'do', d: 're', e: 'mi', f: 'fa', g: 'sol', a: 'la', b: 'si' };
const durations = [{code:'w',beats:4,beat_value:4},{code:'h',beats:2,beat_value:4},
  {code:'q',beats:1,beat_value:4},{code:'8',beats:1,beat_value:8}];

function inherited(el, attr, fallback) {
  for (let node=el;node?.getAttribute;node=node.parentElement) {
    const value=node.style?.getPropertyValue(attr)||node.getAttribute(attr);
    if(value&&value!=='inherit')return value;
  }
  return fallback;
}
function render(clef,key,duration) {
  const div=document.createElement('div');document.body.appendChild(div);
  const renderer=new Renderer(div,Renderer.Backends.SVG);renderer.resize(180,200);
  const context=renderer.getContext();context.setFillStyle('#000');context.setStrokeStyle('#000');
  const stave=new Stave(8,28,100);
  stave.setBegBarType(Barline.type.NONE).setEndBarType(Barline.type.NONE);
  stave.addClef(clef);stave.setContext(context).draw();
  const note=new StaveNote({keys:[key],duration:duration.code,clef,auto_stem:true});
  note.setStave(stave);
  const voice=new Voice({num_beats:duration.beats,beat_value:duration.beat_value});
  voice.setStrict(false).addTickables([note]);
  new Formatter().joinVoices([voice]).formatToStave([voice],stave);
  const noteCenter=(stave.getNoteStartX()+stave.getNoteEndX())/2;
  const tick=note.getTickContext();
  tick.setX(tick.getX()+noteCenter-(note.getNoteHeadBeginX()+note.getNoteHeadEndX())/2);
  voice.draw(context,stave);
  const svg=div.querySelector('svg');
  if(svg.querySelector('[transform]'))throw Error('Unsupported SVG transform');
  const paths=[...svg.querySelectorAll('path')].map(el=>{
    const fill=inherited(el,'fill','black'),stroke=inherited(el,'stroke','none');
    return {d:el.getAttribute('d'),fill:fill==='none'?null:'#000000',
      stroke:stroke==='none'?null:'#000000',strokeWidth:Number.parseFloat(inherited(el,'stroke-width','1'))};
  }).filter(p=>p.d&&(p.fill||p.stroke));
  const staff={left:stave.getX(),right:stave.getX()+stave.getWidth(),
    middleY:stave.getYForLine(2),noteCenter};
  div.remove();
  return {viewBox:[0,0,180,200],staff,paths};
}
const scores=[];
for(const [clef,low] of [['treble',4],['bass',2]]) {
  for(let step=0;step<15;step++) {
    const letter=Object.keys(names)[step%7],key=`${letter}/${low+Math.floor(step/7)}`;
    for(const duration of durations)scores.push({clef,key,name:names[letter],duration:duration.code,...render(clef,key,duration)});
  }
}
const output=path.join(root,'scores.json');
const temporary=path.join(root,`.scores-${process.pid}.tmp`);
try {
  fs.writeFileSync(temporary,JSON.stringify({version:3,renderer:'VexFlow 4.2.3',scores}));
  execFileSync('powershell.exe',['-NoProfile','-STA','-ExecutionPolicy','Bypass','-File',
    path.join(root,'scripts','normalize-scores.ps1'),'-Path',temporary],{stdio:'inherit',windowsHide:true});
  fs.renameSync(temporary,output);
  console.log(`Generated ${scores.length} filled-clef, centered offline scores`);
} finally {
  fs.rmSync(temporary,{force:true});
}
