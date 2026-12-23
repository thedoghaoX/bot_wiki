import { Page, Section, Table } from "grok/canvas";

export default function StopRepeatingMistakes() {
  return (
    <Page title="不要一直重複同一個錯誤" summary="做事的人不能自己打分數。共 6 個步驟。">
      <Section heading="6 個步驟">
        <Table
          columns={["步驟", "怎麼做"]}
          rows={[
            ["1. 切小塊", "一次只做一件事，不要把好幾件綁在一起。"],
            ["2. 分工", "把小工作交給不同的 AI，各自做擅長的。"],
            ["3. 拿掉重複", "新做出來的先跟已有的比對，重複的就不要。"],
            ["4. 用程式驗收", "AI 說「做好了」不算數，用固定的檢查程式確認。"],
            ["5. 換別人檢查", "另找一個沒看過先前對話的人或 AI 挑毛病，通過才算完成。"],
            ["6. 停下來", "連續兩次都沒進步，就停下來換方法，不要一直重試。"],
          ]}
        />
      </Section>
    </Page>
  );
}
