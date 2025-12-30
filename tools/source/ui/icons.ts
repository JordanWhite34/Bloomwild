import {
  Leaf, Sun, Moon, Pause, Play, Settings, BookOpen, BookOpenText, Map, MapPin,
  Compass, ChevronRight, ChevronLeft, ChevronDown, ChevronUp, X, Plus, Minus, Check,
  Heart, Volume2, VolumeX, Music, Music2, Footprints, Hand, Eye, EyeOff,
  ArrowLeft, ArrowRight, ArrowUp, ArrowDown, Target, Crosshair, Dna, Zap,
  Bird, Wind, Apple, Drumstick, Sprout, Egg, Shell, Bone, TentTree, Feather, Waves,
  Shield, ShieldCheck, HeartPulse, Flag, Flower, Flower2, Trophy, Flame,
  RefreshCw, CircleHelp, Info, AlertTriangle, Lock, Unlock, Star, Maximize2, Minimize2,
  LocateFixed, Focus, ScanEye, Maximize, Orbit, Grid2X2, SwitchCamera, Mouse, MousePointer2,
  RotateCcw, RotateCw, Undo2, Redo2, Dices, Trash2, Copy, Pencil, ArrowUpRight,
  FileDown, FileUp, Save, Download, Upload, FolderOpen, Camera, Expand,
  PlusCircle, Move, MoveVertical, CircleDot, Grip, FlipHorizontal, GitFork, Gem, Sparkles,
  PawPrint, Palette, Paintbrush, Pipette, Layers, SlidersHorizontal, Scan, Droplet, TreePine,
  Fish, Squirrel, Undo, PanelRightClose, PanelRightOpen, Mountain, Timer, Rotate3d,
  SunMedium, Eclipse, Rabbit, Amphora, PersonStanding, Keyboard, Joystick,
  Activity, Infinity, LogOut, Triangle, Circle, Swords, WandSparkles, Ribbon, Home,
  HandHeart, Link2, List, Box, BadgeCheck, Route, Fullscreen, MoveRight, Crown, ScrollText,
  TreeDeciduous, Diamond, Navigation, LockOpen, SwatchBook, LeafyGreen, Radar, GripVertical,
  AlignJustify, LoaderCircle, SquareDashedMousePointer, Shrub, EggFried, AudioLines, Gauge, Hourglass
} from 'lucide'

export const drawings:Record<string,any>={
  leaf:Leaf,sun:Sun,moon:Moon,pause:Pause,play:Play,settings:Settings,book:BookOpen,journal:BookOpenText,map:Map,pin:MapPin,compass:Compass,
  right:ChevronRight,left:ChevronLeft,down:ChevronDown,up:ChevronUp,close:X,plus:Plus,minus:Minus,check:Check,heart:Heart,sound:Volume2,
  muted:VolumeX,music:Music,note:Music2,feet:Footprints,hand:Hand,eye:Eye,hidden:EyeOff,back:ArrowLeft,next:ArrowRight,upArrow:ArrowUp,
  downArrow:ArrowDown,target:Target,aim:Crosshair,dna:Dna,bolt:Zap,bird:Bird,wind:Wind,fruit:Apple,meat:Drumstick,plant:Sprout,egg:Egg,
  shell:Shell,bone:Bone,nest:Home,feather:Feather,waves:Waves,shield:Shield,guard:ShieldCheck,health:HeartPulse,flag:Flag,flower:Flower,
  bloom:Flower2,trophy:Trophy,flame:Flame,restart:RefreshCw,help:CircleHelp,info:Info,alert:AlertTriangle,lock:Lock,unlock:Unlock,star:Star,
  grow:Maximize2,shrink:Minimize2,center:LocateFixed,focus:Focus,perception:ScanEye,expand:Maximize,orbit:Orbit,grid:Grid2X2,switch:SwitchCamera,
  mouse:Mouse,cursor:MousePointer2,reset:RotateCcw,repeat:RotateCw,undo:Undo2,redo:Redo2,random:Dices,delete:Trash2,copy:Copy,pencil:Pencil,
  diagonal:ArrowUpRight,saveFile:FileDown,loadFile:FileUp,save:Save,download:Download,upload:Upload,library:FolderOpen,camera:Camera,fit:Expand,
  add:PlusCircle,move:Move,vertical:MoveVertical,dot:CircleDot,grip:Grip,mirror:FlipHorizontal,fork:GitFork,gem:Gem,sparkles:Sparkles,paw:PawPrint,
  palette:Palette,paint:Paintbrush,pipette:Pipette,layers:Layers,sliders:SlidersHorizontal,scan:Scan,drop:Droplet,tree:TreePine,fish:Fish,
  rodent:Squirrel,revert:Undo,hidePanel:PanelRightClose,showPanel:PanelRightOpen,mountain:Mountain,timer:Timer,spin:Rotate3d,
  day:SunMedium,dusk:Eclipse,rabbit:Rabbit,jar:Amphora,body:PersonStanding,keyboard:Keyboard,joystick:Joystick,activity:Activity,free:Infinity,
  exit:LogOut,triangle:Triangle,circle:Circle,fight:Swords,magic:WandSparkles,tie:Ribbon,home:Home,offer:HandHeart,link:Link2,list:List,
  cube:Box,verified:BadgeCheck,route:Route,fullscreen:Fullscreen,run:MoveRight,crown:Crown,story:ScrollText,tree2:TreeDeciduous,diamond:Diamond,
  arrow:Navigation,unlocked:LockOpen,swatch:SwatchBook,greens:LeafyGreen,radar:Radar,gripVertical:Grip,menu:AlignJustify,loading:LoaderCircle,
  place:SquareDashedMousePointer,bush:Shrub,hatch:EggFried,voice:AudioLines,speed:Gauge,hourglass:Hourglass
}
export const custom:Record<string,string>={
  bite:`<path fill="currentColor" stroke="none" d="M6 13C14 4 38 4 43 12l-1 4-4-1-3 9-3-10-4-1-2.5 5-2.2-5-5 .5L14 24l-3-9-5 2zm-1 8 5 2 3 7 3-3 3 7 5 2 5-2 3-6 3 2 3-8 5-2q-1 17-19 22Q6 37 5 21Z"/><path d="M11 10q14-7 27 0M9 31l-2 3m32-3 2 3"/>`,
  sing:`<path fill="currentColor" stroke="none" d="M5 33 11 23 8 14l8 4 7-11 2 8 13-7 2 5-9 8-9 1 6 2 9-3-1 4-9 5-5 9-11 2 5-9-9 6Zm14-14 2 3 5-4-4 .2Z" fill-rule="evenodd"/><path d="m37 5-3-3m9 6 3-1m-5 11 4 2"/>`,
  dash:`<path fill="currentColor" stroke="none" d="m2 16 19 1 8-5 11 2 5 6-3 3-6-2-6 6-8 1-9 10-4-1 7-10-10-1 8-3 7-2-16-1 9-2zM20 11 7 12l9-3 9 1Zm7 20 5-5 5 1 6 7-3 1-6-5-2 4-7 6-4-1ZM5 31l7-1-3 3-7 1Z"/>`,
  sense:`<path d="M4 24C15 7 33 7 44 24 33 41 15 41 4 24Z" stroke-width="3.5"/><circle cx="24" cy="24" r="8" stroke-width="3"/><path d="m24 16-3 8 3 8 3-8Z" fill="currentColor"/><path d="M24 4v4M10 9l3 4m25-4-3 4M10 39l3-4m25 4-3-4m-11 5v4" stroke-width="2.6"/>`,
  jump:`<path d="M8 38Q11 9 38 10m-9-6 10 6-7 11M19 42q2-12 10-18" stroke-width="4"/>`,
  claw:`<path fill="currentColor" stroke="none" d="M16 4 13 17 3 34l5-16Zm12 0-6 20L8 44l6-20Zm14 5-4 14-18 20 9-20Z"/>`,
  level:`<path d="m24 3 18 21-18 21L6 24Z" stroke-width="3"/><path d="M24 10q0 14-11 14 11 0 11 14 0-14 11-14-11 0-11-14Z" fill="currentColor"/>`,
  adaptation:`<path d="M10 4C8 26 40 22 38 44M38 4c2 22-30 18-28 40M12 9h24M14 15h20M14 34h20M12 40h24" stroke-width="3.1"/>`,
  animal:`<path d="M2 19q5 4 11 1l7-3 10 3 4-6 1-6 4 5 4 1 4 5-3 2-5-1-4 6 1 8 3 5-6-1-4-11-8 1-6 5-1 5H9l1-6 2-5q-7 0-10-8Z" fill="currentColor" stroke="none"/>`,
  jaws:`<path d="M3 13 22 7l14 4 9 9-17-1-4 8-2-8-10 3 4 7 21 1 5-4-4 10-17 5L9 35Z" fill="currentColor" stroke="none"/>`,
  tail:`<path d="M7 39Q8 10 25 20T43 6" stroke-width="4"/><path d="M4 39Q4 16 20 18q-8 4-6 22Z" fill="currentColor"/>`,
  spinal:`<path d="M5 35C8 16 41 11 43 30" stroke-width="6"/><path fill="currentColor" d="M11 24 7 10l14 11-1-16 12 13 4-11 4 16Z"/>`
}
export function icon(name:string,size=20,extra=''){
  const attributes='width="'+size+'" height="'+size+'" class="icon '+extra+'" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"'
  if(name in custom)return '<svg viewBox="0 0 48 48" '+attributes+'>'+custom[name]+'</svg>'
  const body=(drawings[name]??drawings.dot).map(([tag,attrs]:[string,Record<string,string>])=>'<'+tag+' '+Object.entries(attrs).map(([key,value])=>key+'="'+value+'"').join(' ')+'/>').join('')
  return '<svg viewBox="0 0 24 24" '+attributes+'>'+body+'</svg>'
}
export const escapeHtml=(v:string)=>v.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;').replaceAll("'",'&#39;')
export function iconButton(name:string,title:string,action:string,more='',size=19){
  return '<button class="icon-button '+more+'" data-act="'+action+'" title="'+title+'" aria-label="'+title+'">'+icon(name,size)+'</button>'
}
export function setContent(el:HTMLElement,html:string){
  if(el.dataset.signature!==html){el.innerHTML=html;el.dataset.signature=html}
}
export function textAt(el:HTMLElement,v:string){
  if(el.textContent!==v)el.textContent=v
}
export function find<T extends HTMLElement=HTMLElement>(selector:string,parent:ParentNode=document){
  return parent.querySelector<T>(selector)!
}
export const key=(label:string)=>'<kbd>'+label+'</kbd>'
