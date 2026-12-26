/* 不启动游戏、不安装挂钩：独立映像夹具 + 真实磁盘 EXE 的重定位映像。 */
#define DllMain CompatibilityDllMain
#include "pause.c"
#undef DllMain
#include <stdlib.h>
static int checks;
static const char *unknown_hash="210CADE2A1DE98550CEF52D012174108189D1A0D3926A22C3A1EC12FB3AE4831";
static void check(int ok,const char *name) {
    if(!ok) {fprintf(stderr,"FAIL %s\n",name);exit(1);}
    printf("PASS %s\n",name);checks++;
}
static void bytes(unsigned char *at,const char *hex) {
    unsigned value;
    while(*hex) {sscanf(hex,"%2x",&value);*at++=(unsigned char)value;hex+=2;}
}
static unsigned char *fixture(void) {
    unsigned char *image=VirtualAlloc(0,0x900000,MEM_COMMIT|MEM_RESERVE,PAGE_READWRITE);
    IMAGE_DOS_HEADER *dos=(void *)image; IMAGE_NT_HEADERS32 *nt=(void *)(image+0x80);
    IMAGE_SECTION_HEADER *s;
    dos->e_magic=IMAGE_DOS_SIGNATURE;dos->e_lfanew=0x80;
    nt->Signature=IMAGE_NT_SIGNATURE;nt->FileHeader.Machine=IMAGE_FILE_MACHINE_I386;
    nt->FileHeader.SizeOfOptionalHeader=sizeof(IMAGE_OPTIONAL_HEADER32);nt->FileHeader.NumberOfSections=2;
    nt->OptionalHeader.Magic=IMAGE_NT_OPTIONAL_HDR32_MAGIC;nt->OptionalHeader.SizeOfImage=0x900000;
    nt->OptionalHeader.SizeOfHeaders=0x1000;s=IMAGE_FIRST_SECTION(nt);
    s[0].VirtualAddress=0x1000;s[0].Misc.VirtualSize=0x5ff000;s[0].Characteristics=IMAGE_SCN_MEM_READ|IMAGE_SCN_MEM_EXECUTE;
    s[1].VirtualAddress=0x600000;s[1].Misc.VirtualSize=0x300000;s[1].Characteristics=IMAGE_SCN_MEM_READ|IMAGE_SCN_MEM_WRITE;
    return image;
}
static void populate(unsigned char *image,int rep,HMODULE lua) {
    unsigned input=rep?0x263550:0x28b260,game_slot=rep?0x7fd65c:0x871678;
    unsigned object_offset=rep?0x1bb60:0x68d78,iat=rep?0x60623c:0x7183d8;
    unsigned char *ref=image+(rep?0x2100:0x2000);
    if(rep) {
        bytes(image+0x2d0380,"83b980bb0100008b1500000000");
        bytes(image+0x263550,"558bec83ec3c5356578bf1");
        bytes(image+0x263d10,"558bec6aff680000000064a1000000005081ec9c000000a10000000033c58945ec535657508d45f464a3000000008bf18975fc");
    } else {
        bytes(image+0x2fd350,"8bd1568b359c16c70083ba788d060000741a8b8ed8b30400");
        bytes(image+0x28b260,"558bec6aff68dd8eaf0064a1000000005083ec3c535657a1b493bf0033c5508d45f464a3000000008bf1");
        bytes(image+0x28c2e0,"538bdc83ec0883e4f883c404558b6b04896c24048bec6aff68ae8faf0064a100000000505381ec78010000a1b493bf0033c58945ec5657508d45f464a3000000008bf1897584");
    }
    bytes(ref,"8b350000000085f6740b8d8e00000000e800000000");
    *(uintptr_t *)(ref+2)=(uintptr_t)(image+game_slot);
    *(unsigned *)(ref+12)=object_offset;
    *(int32_t *)(ref+17)=(int32_t)(image+input-(ref+21));
    *(void **)(image+iat)=(void *)GetProcAddress(lua,"lua_pcallk");
}
static unsigned char *map_exe(const char *path) {
    FILE *f=fopen(path,"rb"); long size; unsigned char *file,*image; unsigned i;
    IMAGE_DOS_HEADER *dos; IMAGE_NT_HEADERS32 *nt; IMAGE_SECTION_HEADER *s;
    IMAGE_DATA_DIRECTORY reloc; unsigned position=0; uintptr_t delta;
    if(!f) return 0;fseek(f,0,SEEK_END);size=ftell(f);rewind(f);file=malloc(size);
    if(fread(file,1,size,f)!=(size_t)size){fclose(f);free(file);return 0;}fclose(f);
    dos=(void *)file;nt=(void *)(file+dos->e_lfanew);s=IMAGE_FIRST_SECTION(nt);
    image=VirtualAlloc(0,nt->OptionalHeader.SizeOfImage,MEM_COMMIT|MEM_RESERVE,PAGE_READWRITE);
    memcpy(image,file,nt->OptionalHeader.SizeOfHeaders);
    for(i=0;i<nt->FileHeader.NumberOfSections;i++) memcpy(image+s[i].VirtualAddress,file+s[i].PointerToRawData,s[i].SizeOfRawData);
    delta=(uintptr_t)image-nt->OptionalHeader.ImageBase;
    reloc=nt->OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_BASERELOC];
    while(position<reloc.Size) {
        IMAGE_BASE_RELOCATION *block=(void *)(image+reloc.VirtualAddress+position);
        WORD *entries=(void *)(block+1); unsigned count;
        if(block->SizeOfBlock<sizeof(*block)) break;
        count=(block->SizeOfBlock-sizeof(*block))/2;
        for(i=0;i<count;i++) if((entries[i]>>12)==IMAGE_REL_BASED_HIGHLOW)
            *(uintptr_t *)(image+block->VirtualAddress+(entries[i]&0xfff))+=delta;
        position+=block->SizeOfBlock;
    }
    free(file);return image;
}

/* 原始磁盘映像没有已绑定的导入表。测试按实测导入槽模拟 Windows 绑定。
   只在私有映像中破坏各处引用，磁盘上的游戏文件不变。 */
static void check_j527(unsigned char *image,HMODULE lua) {
    const Runtime *r;
    unsigned i;
    const struct { unsigned at; const char *message; } changes[]={
        {0x3097eb,"J527 wrong IsPaused field rejected"},
        {0x57209d,"J527 wrong Console input field rejected"},
        {0x5720ae,"J527 wrong Console update field rejected"},
        {0x571fe7,"J527 wrong initial Game global rejected"},
        {0x571ff0,"J527 changed conditional target rejected"},
        {0x571ff8,"J527 changed null branch rejected"},
        {0x5720a8,"J527 wrong update Game global rejected"},
        {0x5720b9,"J527 wrong following Game global rejected"},
        {0x5720a2,"J527 wrong Console input target rejected"},
        {0x2969b0,"J527 wrong input signature rejected"},
        {0x297a20,"J527 wrong render signature rejected"},
        {0x74343c,"J527 mismatched Lua export rejected"}
    };
    *(void **)(image+0x74343c)=(void *)GetProcAddress(lua,"lua_pcallk");
    r=select_runtime(unknown_hash,image,lua);
    check(r && r->console_offset==0x695d8 && r->paused==0x3097e0
          && r->game_ptr==0x8a3638 && r->input==0x2969b0
          && r->render==0x297a20 && r->pcall_iat==0x74343c,
          "actual J527 discovers all pause dependencies");
    for(i=0;i<sizeof(changes)/sizeof(*changes);i++) {
        image[changes[i].at]^=1;
        check(!select_runtime(unknown_hash,image,lua),changes[i].message);
        image[changes[i].at]^=1;
    }
    memcpy(image+0x1000,image+0x572089,64);
    check(!select_runtime(unknown_hash,image,lua),"J527 duplicate input dispatch rejected");
    memset(image+0x1000,0xcc,64);
    memcpy(image+0x1000,image+0x3097e0,48);
    check(!select_runtime(unknown_hash,image,lua),"J527 duplicate pause query rejected");
    memset(image+0x1000,0xcc,48);
    memcpy(image+0x1000,image+0x2969b0,64);
    memset(image+0x2969b0,0xcc,64);
    *(int32_t *)(image+0x5720a2)=0x1000-0x5720a6;
    r=select_runtime(unknown_hash,image,lua);
    check(r && r->input==0x1000,"J527 follows relocated input target");
}

static void check_j514(unsigned char *image,HMODULE lua) {
    const Runtime *selected;
    *(void **)(image+0x73b43c)=(void *)GetProcAddress(lua,"lua_pcallk");
    selected=select_runtime(unknown_hash,image,lua);
    check(selected && selected->input==0x291da0 && selected->render==0x292e10
        && selected->game_ptr==0x89a5f8 && selected->pcall_iat==0x73b43c,
        "actual J514 discovers relocated runtime without a hash allowlist entry");
    {
        PauseImage view; DeathLayout layout;
        check(inspect_image(image,&view),"inspect actual image for death renderer");
        check(discover_death_layout(&view,selected,&layout) && layout.render==0x5b0000 && layout.hints==0x24a60,
            "actual J514 death render and hints discovered with ABI validation");
        { unsigned sites[]={0x3033cc,0x5b0000,0x5b0049,0x5b0058,0x5b0f0b,0x24a60,0x24f24,0x56b9c5};unsigned k;
          for(k=0;k<sizeof(sites)/sizeof(sites[0]);k++) {image[sites[k]]^=1;
            check(!discover_death_layout(&view,selected,&layout),"changed death field, call, entry or ABI rejected");image[sites[k]]^=1;
          }
        }
        /* 同一函数整体移动，内部相对分支不变，仅修改调用点。 */
        memcpy(image+0x2000,image+0x5b0000,0xf10);
        memset(image+0x5b0000,0xcc,0xf10);
        *(int32_t *)(image+0x3033d1)=0x2000-0x3033d5;
        check(discover_death_layout(&view,selected,&layout) && layout.render==0x2000,
            "death renderer relocation accepted without new hash or RVA");
        memcpy(image+0x5b0000,image+0x2000,0xf10);memset(image+0x2000,0xcc,0xf10);
        *(int32_t *)(image+0x3033d1)=0x5b0000-0x3033d5;
    }
    image[0x30419b]^=1;
    check(!select_runtime(unknown_hash,image,lua),"J514 changed Console field rejected");image[0x30419b]^=1;
    image[0x56ae16]^=4;
    check(!select_runtime(unknown_hash,image,lua),"J514 wrong singleton reference rejected");image[0x56ae16]^=4;
    *(void **)(image+0x73b43c)=0;
    check(!select_runtime(unknown_hash,image,lua),"J514 mismatched Lua IAT rejected");
    *(void **)(image+0x73b43c)=(void *)GetProcAddress(lua,"lua_pcallk");
    image[0x292e18]^=1;
    check(!select_runtime(unknown_hash,image,lua),"J514 changed render signature rejected");image[0x292e18]^=1;
    image[0x40]^=1;
    check(select_runtime("modified-non-code",image,lua)!=0,"J514 unrelated modification accepted");
    {
        void *saved=*(void **)(image+0x73b440);
        *(void **)(image+0x73b440)=(void *)GetProcAddress(lua,"lua_pcallk");
        check(!select_runtime(unknown_hash,image,lua),"duplicate Lua IAT identity rejected");
        *(void **)(image+0x73b440)=saved;
        memcpy(image+0x1500,image+0x56ae13,38);
        check(!select_runtime(unknown_hash,image,lua),"ambiguous Game input reference rejected");
        memset(image+0x1500,0xcc,38);
    }
    memcpy(image+0x1000,image+0x304190,40);
    check(!select_runtime(unknown_hash,image,lua),"ambiguous pause signature rejected");
    memset(image+0x1000,0xcc,40);
    memcpy(image+0x1000,image+0x292e10,80);
    check(!select_runtime(unknown_hash,image,lua),"ambiguous render signature rejected");
    memset(image+0x292e10,0xcc,80);
    selected=select_runtime(unknown_hash,image,lua);
    check(selected && selected->render==0x1000,"render relocated again without new version data");
    memcpy(image+0x1100,image+0x291da0,80);
    memset(image+0x291da0,0xcc,80);
    *(int32_t *)(image+0x56ae24)=0x1100-0x56ae28;
    selected=select_runtime(unknown_hash,image,lua);
    check(selected && selected->input==0x1100,"input relocated again through verified call relationship");
    memcpy(image+0x1200,image+0x304190,80);memset(image+0x304190,0xcc,80);
    selected=select_runtime(unknown_hash,image,lua);
    check(selected && selected->paused==0x1200,"pause query relocated without version data");
    *(uintptr_t *)(image+0x56ae15)=(uintptr_t)(image+0x89a6f8);
    *(uintptr_t *)(image+0x56ae2a)=(uintptr_t)(image+0x89a6f8);
    selected=select_runtime(unknown_hash,image,lua);
    check(selected && selected->game_ptr==0x89a6f8,"both independent references track relocated Game slot");
}

int main(int argc,char **argv) {
    HMODULE lua; unsigned char *image; int rep; const Runtime *selected;
    char *logtext;size_t logsize,logcapacity;
    if(argc!=3) {fprintf(stderr,"usage: compatibility-test Lua.dll official-RepPlus.exe\n");return 2;}
    lua=LoadLibraryA(argv[1]);check(lua!=0,"load real Lua exports");
    logfile=tmpfile();check(logfile!=0,"capture diagnostic log");
    for(rep=0;rep<2;rep++) {
        unsigned input=rep?0x263550:0x28b260,field=rep?0x2d0382:0x2fd35b;
        unsigned iat=rep?0x60623c:0x7183d8,reference=rep?0x2102:0x2002;
        image=fixture();populate(image,rep,lua);
        selected=select_runtime(unknown_hash,image,lua);
        check(selected && selected->input==input,rep?"unknown Rep selects compatible backend":"exact reported hash selects compatible Rep+ backend");
        image[0x900]=0x42;
        check(select_runtime("different-hash",image,lua)==selected,"unrelated bytes do not gate compatibility");
        image[input+2]^=1;check(!select_runtime(unknown_hash,image,lua),"input mismatch blocks before hooks");image[input+2]^=1;
        image[field]^=1;check(!select_runtime(unknown_hash,image,lua),"wrong console field is diagnosed");image[field]^=1;
        image[reference]^=4;check(!select_runtime(unknown_hash,image,lua),"wrong game global reference is diagnosed");image[reference]^=4;
        *(void **)(image+iat)=0;check(!select_runtime(unknown_hash,image,lua),"wrong Lua IAT is diagnosed");
        populate(image,rep,lua);
        check(select_runtime(selected->sha256,image,lua)==selected,"known hash preserves backend selection");
        base=image;runtime=selected;game_memory_status=-1;
        check(!game(),"game not created waits without dereferencing null");
        *(void **)(image+selected->game_ptr)=(void *)1;
        check(!game(),"invalid object memory fails without access violation");
        *(void **)(image+selected->game_ptr)=image+0x600000;
        check(game()==image+0x600000,"valid object state becomes ready");
        VirtualFree(image,0,MEM_RELEASE);
    }
    image=fixture();populate(image,0,lua);populate(image,1,lua);
    check(!select_runtime(unknown_hash,image,lua),"ambiguous candidates do not select arbitrarily");
    VirtualFree(image,0,MEM_RELEASE);
    image=fixture();populate(image,1,lua);
    memset(image+0x2100,0,48);
    bytes(image+0x3000,"e800000000c745fcffffffffa300000000e800000000");
    *(uintptr_t *)(image+0x300d)=(uintptr_t)(image+0x7fd65c);
    bytes(image+0x3100,"8d8f60bb0100e800000000");
    *(int32_t *)(image+0x3107)=0x263550-0x310b;
    selected=select_runtime(unknown_hash,image,lua);
    check(selected && selected->input==0x263550,"Rep singleton constructor reference supports older call layout");
    image[0x3102]^=4;
    check(!select_runtime(unknown_hash,image,lua),"Rep constructor alone cannot validate console input target");
    image[0x3102]^=4;
    image[0x300d]^=4;
    check(!select_runtime(unknown_hash,image,lua),"Rep wrong singleton assignment is rejected");
    VirtualFree(image,0,MEM_RELEASE);
    image=fixture();populate(image,0,lua);
    check(!select_runtime(unknown_hash,image,0),"missing Lua export provider is diagnosed");
    ((IMAGE_NT_HEADERS32 *)(image+0x80))->FileHeader.Machine=IMAGE_FILE_MACHINE_AMD64;
    check(!select_runtime(unknown_hash,image,lua),"wrong PE architecture is diagnosed");
    VirtualFree(image,0,MEM_RELEASE);
    image=fixture();
    bytes(image+0x2f92a0,"8bd1568b3500000000");
    *(void **)(image+0x6aa278)=(void *)GetProcAddress(lua,"lua_pcallk");
    selected=select_runtime("CEB598B4E5E03DABBD2DA6EA322A9AA6FFC66FCC377AEEA4391F008403B7FAA4",image,lua);
    check(selected && selected->independent_pause,"known REPENTOGON selection is preserved");
    check(!select_runtime(unknown_hash,image,lua),"unknown independent backend is not mistaken for Rep");
    VirtualFree(image,0,MEM_RELEASE);
    image=fixture();
    bytes(image+0x304190,"8bd1568b350000000083ba6894060000741a");
    bytes(image+0x292050,"558bec6aff680000000064a1000000005083ec3c535657a10000000033c5508d45f464a3000000008bf1");
    bytes(image+0x2930c0,"538bdc83ec0883e4f883c404558b6b04896c24048bec6aff680000000064a100000000505381ec78010000a10000000033c58945ec5657508d45f464a3000000008bf1897588");
    bytes(image+0x2000,"8b350000000085f6740b8d8e68940600e800000000");
    *(uintptr_t *)(image+0x2002)=(uintptr_t)(image+0x899538);
    *(int32_t *)(image+0x2011)=0x292050-0x2015;
    *(void **)(image+0x73a43c)=(void *)GetProcAddress(lua,"lua_pcallk");
    check(select_runtime(runtimes[3].sha256,image,lua)==&runtimes[3],"known J510 fixture retains full fixed-layout verification");
    check(select_runtime(unknown_hash,image,lua)==&runtimes[3],"unknown hash J510 fixture retains compatible selection");
    image[0x30419b]^=1;
    check(!select_runtime(runtimes[3].sha256,image,lua),"known J510 fixture rejects field drift");
    image[0x30419b]^=1;
    bytes(image+0x5afb20,"538bdc83ec0883e4f8");bytes(image+0x3033ca,"8d8f20d50100e84bc72a00");
    bytes(image+0x5afb61,"8bf989bdccfeffff833f00");bytes(image+0x5b0a15,"8be55d8be35bc3");
    bytes(image+0x24a60,"538bdc83ec0883e4f8");bytes(image+0x56b5ef,"8d8f28ac0400e86694abff");bytes(image+0x24f1e,"8be55d8be35bc3");
    check(death_layout_matches(image,0x900000,runtimes[3].sha256),"known J510 death fixture preserves legacy capability");
    {unsigned sites[]={0x5afb20,0x3033ca,0x5afb61,0x5b0a15,0x24a60,0x56b5ef,0x24f1e};unsigned k;
      for(k=0;k<7;k++){image[sites[k]]^=1;check(!death_layout_matches(image,0x900000,runtimes[3].sha256),"known J510 death drift rejected");image[sites[k]]^=1;}}
    VirtualFree(image,0,MEM_RELEASE);
    /* 即使本机已升级，也实际执行旧的 J514 结构路径。 */
    image=fixture();
    {
        IMAGE_NT_HEADERS32 *nt=(void *)(image+0x80);
        IMAGE_DATA_DIRECTORY *iat=&nt->OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_IAT];
        iat->VirtualAddress=0x73b43c; iat->Size=8;
        *(void **)(image+0x73b43c)=(void *)GetProcAddress(lua,"lua_pcallk");
        bytes(image+0x304190,"8bd1568b350000000083ba6894060000741a8b8e000000008b86000000003bc8");
        bytes(image+0x291da0,"558bec6aff680000000064a1000000005083ec3c535657a10000000033c5508d45f464a3000000008bf1");
        bytes(image+0x292e10,"538bdc83ec0883e4f883c404558b6b04896c24048bec6aff680000000064a100000000505381ec78010000a10000000033c58945ec5657508d45f464a3000000008bf1897588");
        bytes(image+0x2000,"8b350000000085f6740b8d8e68940600e8000000008b0d000000008d8968940600e800000000");
        *(uintptr_t *)(image+0x2002)=*(uintptr_t *)(image+0x2017)=(uintptr_t)(image+0x89a5f8);
        *(int32_t *)(image+0x2011)=0x291da0-0x2015;
        selected=select_runtime(unknown_hash,image,lua);
        check(selected && selected->console_offset==0x69468 && selected->game_ptr==0x89a5f8
            && selected->input==0x291da0 && selected->render==0x292e10,"J514 structural fixture preserved");
        image[0x2017]^=4;
        check(!select_runtime(unknown_hash,image,lua),"J514 conflicting singleton rejected");
    }
    VirtualFree(image,0,MEM_RELEASE);
    image=map_exe(argv[2]);check(image!=0,"map actual Rep+ EXE without execution");
    { PauseImage view;
      check(inspect_image(image,&view) && view.size>=0x89a6fc,"Rep+ test image has expected bounds");
    }
    if(!memcmp(image+0x3097e0,"\x8b\xd1\x56\x8b\x35",5)) {
        check_j527(image,lua);
    } else {
        check(!memcmp(image+0x304190,"\x8b\xd1\x56\x8b\x35",5),"recognized J514 test image");
        check_j514(image,lua);
    }
    VirtualFree(image,0,MEM_RELEASE);
    logcapacity=(size_t)ftell(logfile)+1;
    logtext=malloc(logcapacity);check(logtext!=0,"allocate complete diagnostic capture");
    rewind(logfile);logsize=fread(logtext,1,logcapacity-1,logfile);logtext[logsize]=0;
    check(strstr(logtext,"UNKNOWN_HASH compatibility_probe") && strstr(logtext,"COMPATIBLE_UNKNOWN_HASH"),"unknown hash logs both probe and successful selection");
    check(strstr(logtext,"check=console_field") && strstr(logtext,"check=game_console_reference") && strstr(logtext,"check=pcall_iat"),"diagnostics identify failed dependency checks");
    check(strstr(logtext,"DISABLED ambiguous_compatible_runtime") && strstr(logtext,"DISABLED no_compatible_runtime"),"terminal reasons are observable");
    free(logtext);fclose(logfile);logfile=0;
    printf("COMPATIBILITY_PASS assertions=%d synthetic=Rep,Rep+ actual=Rep+ no_game_execution\n",checks);return 0;
}
