unit Floria.Toolkit.Backend.XCB;


interface

{$IFNDEF WINDOWS}
uses
  Floria.Toolkit.Window, Floria.Toolkit.Backend.X11;

type
  TFtXCBWindow = Floria.Toolkit.Backend.X11.TFtX11Window;
  TFtX11Window = Floria.Toolkit.Backend.X11.TFtX11Window;
  TFtCustomWindow = Floria.Toolkit.Window.TFtCustomWindow;
  TFtWindowType = Floria.Toolkit.Window.TFtWindowType;
  TFtSelectionLostHandler = Floria.Toolkit.Window.TFtSelectionLostHandler;
  TFtEventFilterFunc = Floria.Toolkit.Backend.X11.TFtEventFilterFunc;
  TFtEventFilterEvent = Floria.Toolkit.Backend.X11.TFtEventFilterEvent;
  TFtTickProc = Floria.Toolkit.Backend.X11.TFtTickProc;
  TFtTickEvent = Floria.Toolkit.Backend.X11.TFtTickEvent;
  TFtRuntimeTickEvent = Floria.Toolkit.Backend.X11.TFtRuntimeTickEvent;

procedure FtRegisterEventFilter(AFilter: TFtEventFilterFunc); overload;
procedure FtRegisterEventFilter(AFilter: TFtEventFilterEvent); overload;
procedure FtSetTickCallback(ACallback: TFtTickProc); overload;
procedure FtSetTickCallback(ACallback: TFtTickEvent); overload;
procedure FtRegisterRuntimeTick(ACallback: TFtRuntimeTickEvent);
procedure FtUnregisterRuntimeTick(ACallback: TFtRuntimeTickEvent);
{$ENDIF}

implementation

{$IFNDEF WINDOWS}
procedure FtRegisterEventFilter(AFilter: TFtEventFilterFunc);
begin
  Floria.Toolkit.Backend.X11.FtRegisterEventFilter(AFilter);
end;

procedure FtRegisterEventFilter(AFilter: TFtEventFilterEvent);
begin
  Floria.Toolkit.Backend.X11.FtRegisterEventFilter(AFilter);
end;

procedure FtSetTickCallback(ACallback: TFtTickProc);
begin
  Floria.Toolkit.Backend.X11.FtSetTickCallback(ACallback);
end;

procedure FtSetTickCallback(ACallback: TFtTickEvent);
begin
  Floria.Toolkit.Backend.X11.FtSetTickCallback(ACallback);
end;

procedure FtRegisterRuntimeTick(ACallback: TFtRuntimeTickEvent);
begin
  Floria.Toolkit.Backend.X11.FtRegisterRuntimeTick(ACallback);
end;

procedure FtUnregisterRuntimeTick(ACallback: TFtRuntimeTickEvent);
begin
  Floria.Toolkit.Backend.X11.FtUnregisterRuntimeTick(ACallback);
end;
{$ENDIF}

end.
