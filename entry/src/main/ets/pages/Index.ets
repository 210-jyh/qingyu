import {
  Sensor, SENSORS, DEVICES, Rule, Snapshot, SceneLog, SceneEngine, initialScene, condition, action
} from '../model/SceneEngine';
import { SceneRepository } from '../store/SceneRepository';

const PAPER: string = '#EFF3EB';
const WHITE: string = '#FFFFFF';
const INK: string = '#142B23';
const MUTED: string = '#51695F';
const FOREST: string = '#174A39';
const MINT: string = '#DDF0CE';
const LINE: string = '#DCE6DB';

@Component
struct DeviceRow {
  @Prop label: string = '';
  @Prop active: boolean = false;
  onToggle: (value: boolean) => void = () => {};

  build() {
    Row({ space: 12 }) {
      Text(this.active ? '●' : '○')
        .fontSize(18).fontColor(FOREST).width(38).height(38).textAlign(TextAlign.Center)
        .backgroundColor(this.active ? MINT : PAPER).borderRadius(12)
      Column({ space: 4 }) {
        Text(this.label).fontSize(16).fontWeight(FontWeight.Medium).fontColor(INK)
        Text(this.active ? '运行中' : '已关闭').fontSize(12).fontColor(MUTED)
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Toggle({ type: ToggleType.Switch, isOn: this.active })
        .selectedColor(FOREST).accessibilityText(this.label).onChange(this.onToggle)
    }
    .width('100%').padding(12).backgroundColor(WHITE).borderRadius(16)
  }
}

@Entry
@Component
struct Index {
  @State scene: Snapshot = initialScene();
  @State ready: boolean = false;
  @State busy: boolean = false;
  @State message: string = '';
  @State tab: number = 0;
  @State editing: boolean = false;
  @State ruleId: number = 0;
  @State ruleName: string = '';
  @State sensorIndex: number = 0;
  @State lowerBound: boolean = true;
  @State threshold: string = '';
  @State deviceIndex: number = 0;
  @State turnOn: boolean = true;
  @State ruleEnabled: boolean = true;
  @State formError: string = '';
  private engine: SceneEngine = new SceneEngine();
  private repository?: SceneRepository;

  aboutToAppear(): void {
    void this.load();
  }

  private async load(): Promise<void> {
    this.busy = true;
    this.message = '';
    try {
      const context = this.getUIContext().getHostContext();
      if (!context) {
        throw new Error('找不到应用上下文');
      }
      this.repository = new SceneRepository(context);
      this.scene = await this.repository.load();
      this.ready = true;
    } catch {
      this.message = '读取温室存档失败，请重试';
    } finally {
      this.busy = false;
    }
  }

  private async apply(change: () => Snapshot, success: string): Promise<boolean> {
    const repository: SceneRepository | undefined = this.repository;
    if (!this.ready || this.busy || !repository) {
      return false;
    }
    this.busy = true;
    this.message = '';
    try {
      const next: Snapshot = change();
      await repository.save(next);
      this.scene = next;
      this.message = success;
      return true;
    } catch (error) {
      this.message = (error as Error).message || '保存失败，请重试';
      return false;
    } finally {
      this.busy = false;
    }
  }

  private simulate(values: number[]): void {
    void this.apply(() => this.engine.evaluate(this.scene, values, Date.now()), '环境已应用 · 联动结果见记录');
  }

  private adjust(index: number, direction: number): void {
    const values: number[] = this.scene.environment.slice();
    const sensor: Sensor = SENSORS[index];
    values[index] = Math.max(0, Math.min(sensor.max, values[index] + direction * sensor.step));
    if (values[index] !== this.scene.environment[index]) {
      this.simulate(values);
    }
  }

  private openEditor(rule?: Rule): void {
    this.ruleId = rule ? rule.id : 0;
    this.ruleName = rule ? rule.name : '';
    this.sensorIndex = rule ? rule.sensor : 0;
    this.lowerBound = rule ? rule.atLeast : true;
    this.threshold = rule ? rule.threshold.toString() : '';
    this.deviceIndex = rule ? rule.device : 0;
    this.turnOn = rule ? rule.turnOn : true;
    this.ruleEnabled = rule ? rule.enabled : true;
    this.formError = '';
    this.message = '';
    this.editing = true;
  }

  private async saveEditor(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.formError = '';
    if (!/^\d+$/.test(this.threshold.trim())) {
      this.formError = '请输入整数阈值';
      return;
    }
    const rule: Rule = {
      id: this.ruleId, name: this.ruleName, sensor: this.sensorIndex, atLeast: this.lowerBound,
      threshold: Number(this.threshold), device: this.deviceIndex, turnOn: this.turnOn, enabled: this.ruleEnabled
    };
    if (await this.apply(() => this.engine.saveRule(this.scene, rule), '规则已保存')) {
      this.editing = false;
    } else {
      this.formError = this.message;
      this.message = '';
    }
  }

  private toggleRule(rule: Rule, enabled: boolean): void {
    const updated: Rule = {
      id: rule.id, name: rule.name, sensor: rule.sensor, atLeast: rule.atLeast, threshold: rule.threshold,
      device: rule.device, turnOn: rule.turnOn, enabled: enabled
    };
    void this.apply(() => this.engine.saveRule(this.scene, updated), enabled ? '规则已启用' : '规则已暂停');
  }

  private async removeRule(): Promise<void> {
    const id: number = this.ruleId;
    if (await this.apply(() => this.engine.deleteRule(this.scene, id), '规则已删除')) {
      this.editing = false;
    }
  }

  onBackPress(): boolean {
    if (this.editing) {
      if (!this.busy) {
        this.editing = false;
      }
      return true;
    }
    return false;
  }

  @Builder
  Section(label: string) {
    Text(label).fontSize(18).fontWeight(FontWeight.Bold).fontColor(INK)
      .width('100%').margin({ top: 4 })
  }

  @Builder
  Chip(label: string, selected: boolean, tap: () => void) {
    Button(label).type(ButtonType.Normal).borderRadius(10).height(36).fontSize(13)
      .padding({ left: 10, right: 10 }).fontColor(FOREST)
      .backgroundColor(selected ? MINT : WHITE).onClick(tap)
  }

  @Builder
  Dashboard() {
    Scroll() {
      Column({ space: 12 }) {
        Column({ space: 12 }) {
          Text('温室环境').fontSize(22).fontWeight(FontWeight.Bold).fontColor(WHITE)
          Row({ space: 10 }) {
            ForEach(SENSORS, (sensor: Sensor, index: number) => {
              Column({ space: 5 }) {
                Text(sensor.name).fontSize(12).fontColor('#C1DFCC').maxLines(1)
                Text(this.scene.environment[index].toString()).fontSize(25).fontWeight(FontWeight.Bold)
                  .fontColor(WHITE).maxLines(1).minFontSize(14).maxFontSize(25)
                Text(sensor.unit).fontSize(11).fontColor('#C1DFCC')
              }.alignItems(HorizontalAlign.Start).padding(10).layoutWeight(1).borderRadius(12)
                .backgroundColor('#235D47')
            }, (sensor: Sensor) => sensor.name)
          }.width('100%')
        }.width('100%').alignItems(HorizontalAlign.Start).padding(16).backgroundColor(FOREST).borderRadius(20)
        this.Section('模拟环境')
        Flex({ wrap: FlexWrap.Wrap }) {
          this.Chip('午后高温', false, () => this.simulate([34, 58, 14000]))
          this.Chip('空气干燥', false, () => this.simulate([26, 39, 8500]))
          this.Chip('阴天低光', false, () => this.simulate([24, 70, 2800]))
        }.width('100%')
        Column({ space: 3 }) {
          ForEach(SENSORS, (sensor: Sensor, index: number) => {
            Row({ space: 8 }) {
              Text(sensor.name).fontSize(14).fontColor(INK).layoutWeight(1)
              Button('−').fontSize(17).width(42).height(34).fontColor(FOREST).backgroundColor(PAPER)
                .accessibilityText('降低' + sensor.name).onClick(() => this.adjust(index, -1))
              Text(this.scene.environment[index] + ' ' + sensor.unit).fontSize(13).fontColor(MUTED)
                .width(82).textAlign(TextAlign.Center)
              Button('+').fontSize(17).width(42).height(34).fontColor(FOREST).backgroundColor(PAPER)
                .accessibilityText('提高' + sensor.name).onClick(() => this.adjust(index, 1))
            }.width('100%').height(42)
          }, (sensor: Sensor) => sensor.name)
        }.width('100%').padding(12).backgroundColor(WHITE).borderRadius(16)
        this.Section('设备控制')
        ForEach(DEVICES, (device: string, index: number) => {
          DeviceRow({ label: device, active: this.scene.devices[index],
            onToggle: (value: boolean) => {
              if (value !== this.scene.devices[index]) {
                void this.apply(() => this.engine.control(this.scene, index, value, Date.now()), '设备状态已保存');
              }
            } })
        }, (device: string) => device)
      }.width('100%').padding({ left: 20, right: 20, top: 8, bottom: 20 })
    }.scrollBar(BarState.Off).width('100%')
  }

  @Builder
  Rules() {
    Scroll() {
      Column({ space: 12 }) {
        Row({ space: 8 }) {
          Column({ space: 4 }) {
            Text('联动规则').fontSize(22).fontWeight(FontWeight.Bold).fontColor(INK)
            Text('列表靠前的规则优先执行').fontSize(12).fontColor(MUTED)
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          Button('新建规则').height(38).fontSize(14).backgroundColor(FOREST).onClick(() => this.openEditor())
        }.width('100%').margin({ bottom: 6 })
        if (this.scene.rules.length === 0) {
          Text('暂无规则。新建规则后，调整环境即可验证联动。')
            .width('100%').padding(16).fontSize(14).fontColor(MUTED).backgroundColor(WHITE).borderRadius(16)
        }
        ForEach(this.scene.rules, (rule: Rule, index: number) => {
          Column({ space: 10 }) {
            Row({ space: 8 }) {
              Text(rule.name).fontSize(17).fontWeight(FontWeight.Bold).fontColor(INK).layoutWeight(1)
              Toggle({ type: ToggleType.Switch, isOn: rule.enabled }).selectedColor(FOREST)
                .accessibilityText(rule.name + '启用').onChange((enabled: boolean) => {
                  if (enabled !== rule.enabled) {
                    this.toggleRule(rule, enabled);
                  }
                })
            }.width('100%')
            Text(condition(rule) + ' → ' + action(rule)).fontSize(14).fontColor(FOREST)
            Row() {
              Text('优先级 ' + (index + 1)).fontSize(12).fontColor(MUTED).layoutWeight(1)
              this.Chip('编辑', true, () => this.openEditor(rule))
            }.width('100%')
          }.alignItems(HorizontalAlign.Start).width('100%').padding(16).backgroundColor(WHITE).borderRadius(16)
        }, (rule: Rule) => JSON.stringify(rule))
      }.width('100%').padding({ left: 20, right: 20, top: 10, bottom: 20 })
    }.scrollBar(BarState.Off).width('100%')
  }

  @Builder
  Logs() {
    Scroll() {
      Column({ space: 12 }) {
        Text('联动记录').fontSize(22).fontWeight(FontWeight.Bold).fontColor(INK)
        Text('最近 ' + this.scene.logs.length + ' 条操作').fontSize(13).fontColor(MUTED)
        if (this.scene.logs.length === 0) {
          Text('暂无记录。应用模拟环境或切换设备后，此处将显示处理结果。')
            .fontSize(14).fontColor(MUTED).width('100%').padding(16).backgroundColor(WHITE).borderRadius(16)
        }
        ForEach(this.scene.logs, (log: SceneLog) => {
          Column({ space: 8 }) {
            Text(log.title).fontSize(16).fontWeight(FontWeight.Bold).fontColor(INK)
            Text(log.detail).fontSize(14).fontColor(FOREST)
            Text(new Date(log.time).toLocaleString()).fontSize(12).fontColor(MUTED)
          }.alignItems(HorizontalAlign.Start).width('100%').padding(16).backgroundColor(WHITE).borderRadius(16)
        }, (log: SceneLog) => log.id.toString())
      }.alignItems(HorizontalAlign.Start).width('100%').padding({ left: 20, right: 20, top: 10, bottom: 20 })
    }.scrollBar(BarState.Off).width('100%')
  }

  @Builder
  Editor() {
    Scroll() {
      Column({ space: 12 }) {
        Row({ space: 12 }) {
          this.Chip('返回', false, () => { this.editing = false; })
          Text(this.ruleId === 0 ? '新建规则' : '编辑规则').fontSize(22).fontWeight(FontWeight.Bold).fontColor(INK)
        }.width('100%')
        this.Section('规则名称')
        TextInput({ text: this.ruleName, placeholder: '例如：高温排风' }).height(44).maxLength(16)
          .backgroundColor(WHITE).onChange((value: string) => { this.ruleName = value; })
        this.Section('当环境满足')
        Row({ space: 8 }) {
          ForEach(SENSORS, (sensor: Sensor, index: number) => {
            this.Chip(sensor.name, this.sensorIndex === index, () => { this.sensorIndex = index; })
          }, (sensor: Sensor) => sensor.name)
        }.width('100%')
        Row({ space: 8 }) {
          this.Chip('大于等于', this.lowerBound, () => { this.lowerBound = true; })
          this.Chip('小于等于', !this.lowerBound, () => { this.lowerBound = false; })
        }.width('100%')
        TextInput({ text: this.threshold, placeholder: '阈值 0–' + SENSORS[this.sensorIndex].max +
          ' ' + SENSORS[this.sensorIndex].unit }).type(InputType.Number).height(44).maxLength(6)
          .backgroundColor(WHITE).onChange((value: string) => { this.threshold = value; })
        this.Section('执行设备动作')
        Row({ space: 8 }) {
          ForEach(DEVICES, (device: string, index: number) => {
            this.Chip(device, this.deviceIndex === index, () => { this.deviceIndex = index; })
          }, (device: string) => device)
        }.width('100%')
        Row({ space: 8 }) {
          this.Chip('开启', this.turnOn, () => { this.turnOn = true; })
          this.Chip('关闭', !this.turnOn, () => { this.turnOn = false; })
        }.width('100%')
        if (this.formError.length > 0) {
          Text(this.formError).fontSize(14).fontColor('#9B3427').width('100%')
        }
        Button('保存规则').width('100%').height(44).backgroundColor(FOREST)
          .onClick(() => { void this.saveEditor(); })
        if (this.ruleId > 0) {
          Button('删除规则').width('100%').height(40).backgroundColor(WHITE).fontColor('#9B3427')
            .onClick(() => {
              AlertDialog.show({
                title: '删除这条规则？',
                message: '删除后，环境变化将不再触发这条规则。',
                primaryButton: { value: '取消', action: () => {} },
                secondaryButton: { value: '删除', action: () => { void this.removeRule(); } }
              });
            })
        }
      }.width('100%').padding({ left: 20, right: 20, top: 8, bottom: 20 })
    }.scrollBar(BarState.Off).width('100%').layoutWeight(1)
  }

  build() {
    Column() {
      Row() {
        Column({ space: 2 }) {
          Text('青阈').fontSize(32).fontWeight(FontWeight.Bold).fontColor(INK)
          Text('智能温室').fontSize(13).fontColor(MUTED)
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Text(this.busy ? '处理中' : '本地仿真').fontSize(12).fontColor(FOREST)
          .backgroundColor(MINT).borderRadius(10).padding(8)
      }.width('100%').padding({ left: 20, right: 20, top: 13, bottom: 13 })
      if (this.message.length > 0) {
        Text(this.message).fontSize(13).fontColor(FOREST).width('100%')
          .padding({ left: 20, right: 20, top: 7, bottom: 7 }).backgroundColor(MINT)
      }
      if (!this.ready) {
        if (this.busy) {
          LoadingProgress().width(32).height(32).color(FOREST)
        } else {
          Button('重新读取').backgroundColor(FOREST).onClick(() => { void this.load(); })
        }
      } else if (this.editing) {
        this.Editor()
      } else {
        Tabs({ barPosition: BarPosition.End, index: this.tab }) {
          TabContent() { this.Dashboard() }.tabBar('温室')
          TabContent() { this.Rules() }.tabBar('规则')
          TabContent() { this.Logs() }.tabBar('记录')
        }.barHeight(51).barBackgroundColor(WHITE).divider({ strokeWidth: 1, color: LINE })
          .layoutWeight(1).onChange((index: number) => { this.tab = index; this.message = ''; })
      }
    }.width('100%').height('100%').backgroundColor(PAPER)
  }
}
